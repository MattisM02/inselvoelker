extends RefCounted
## Vierbeiner der Tier-Bibliothek: Reh, Rehbock, Kitz, Hirsch, Wildschwein, Frischling, Fuchs, Dachs, Ziege, Steinbock,
## Schaf, Widder, Lamm, Heidschnucke, Kuh, Rind, Kalb, Schwein, Esel, Pferd, Fohlen, Hund, Katze, Hausziege, Ziegenbock, Zicklein, Ferkel, Ochse, Pony, Hirschkuh, Wolf.
## Ein Körperbau, ein Satz Tätigkeiten; jede Art ist nur eine Zeile Maße und Farben (ARTEN).
## Gerüst und Shader kommen aus der Figuren-Bibliothek (fig_rig.gd), gleiche INSTANCE_CUSTOM-Kanäle.
## Vorzeichen: Bein x < 0 = nach vorn, Lauf (Unterbein) x > 0 = anwinkeln, Hals/Kopf x > 0 = senken,
## Schwanz x > 0 = heben, Ohren x < 0 = anlegen.

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const N = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")

const NAMEN: Array = ["stehen", "gehen", "aesen", "sichern", "liegen", "fliehen"]
const STEHEN := 0
const GEHEN := 1
const AESEN := 2
const SICHERN := 3
const LIEGEN := 4
const FLIEHEN := 5
## Empfohlener Takt (Bogenmaß je Sekunde) bei takt = 1; je Art mal `takt`.
const TEMPO: Array = [1.4, 6.2, 1.5, 1.1, 1.0, 13.0]
const RUHE: Array = [STEHEN, AESEN, AESEN, SICHERN, LIEGEN]
const GANG := GEHEN
const FLUCHT := FLIEHEN
const WACH := SICHERN
const LUFT := false

const RUMPF := 1
const HALS := 2
const KOPF := 3
const VL := 4
const VR := 5
const HL := 6
const HR := 7
const SCHWANZ := 8
const VL2 := 9
const VR2 := 10
const HL2 := 11
const HR2 := 12
const OHREN := 13

const AUGE := Color("#2f2520")
const HUF := Color("#3a2e27")
const HORN := Color("#d8c9a6")
const WEISS := Color("#f3ecdc")

## Grundwerte; jede Art überschreibt, was abweicht. Längen in Metern.
##   h = Beinlänge (Höhe der Hüfte), lang = Abstand Vorder- zu Hinterbein, breit = halber Beinabstand,
##   rumpf = Halbachsen des Rumpfs, hals = Länge, hals_w = Winkel über der Waagerechten, hals_d = Dicke,
##   kopf/schnauze = Breite, Höhe, Länge, kopf_w = Neigung, ohr = Länge und Breite, ohr_w = seitliche Neigung,
##   w = Ausschlag der Beine im Gang, gal = im Galopp, sprung = Höhe des Galoppsprungs, takt = Faktor aufs Tempo.
const GRUND := {
	"h": 0.5, "lang": 0.5, "breit": 0.1, "rumpf": Vector3(0.16, 0.18, 0.38), "hals": 0.3, "hals_w": 1.0, "hals_d": 0.08,
	"kopf": Vector3(0.11, 0.12, 0.16), "schnauze": Vector3(0.07, 0.07, 0.1), "kopf_w": 0.3, "ohr": Vector2(0.12, 0.06),
	"ohr_w": 0.45, "bein_d": 0.05, "schwanz": "stummel", "schwanz_l": 0.1, "fell": Color("#a9744a"),
	"bauch": Color("#d9c3a0"), "bein": Color("#8a5d3c"), "nase": Color("#3a2e27"), "schnauze_f": null, "hals_f": null,
	"schwanz_f": null, "geweih": 0.0, "hoerner": 0.0, "horn_art": "bogen", "hauer": false, "kamm": false,
	"flecken": null, "spiegel": false, "maehne": null, "bart": false, "brust": false, "euter": false, "blesse": false,
	"w": 0.42, "gal": 0.8, "sprung": 0.1, "takt": 1.0, "aes": null, "sicher": -0.28, "heb": false, "wuehlt": false,
	"kaut": false, "schwanz_flucht": 0.9, "scheu": 9.0, "zahm": false,
	# kopf_f = Farbe des Kopfs (sonst fell), bein_o = Farbe des Oberbeins, wolle = Wollballen in dieser Farbe,
	# streif = dunkle Streifen durchs Gesicht (Dachs), streifen = helle Längsstreifen (Frischling),
	# tupfen = helle Flecken auf dem Rücken (Kitz).
	"kopf_f": null, "bein_o": null, "wolle": null, "streif": null, "streifen": null, "tupfen": null,
}

const ARTEN := {
	"reh": {"spiegel": true, "heb": true, "sprung": 0.16, "scheu": 10.0},
	"rehbock": {"spiegel": true, "heb": true, "sprung": 0.16, "geweih": 0.2, "fell": Color("#a06c44"), "scheu": 10.0},
	"hirsch": {
		"h": 0.85, "lang": 0.8, "breit": 0.15, "rumpf": Vector3(0.24, 0.27, 0.6), "hals": 0.5, "hals_d": 0.13,
		"kopf": Vector3(0.16, 0.17, 0.24), "schnauze": Vector3(0.1, 0.1, 0.16), "ohr": Vector2(0.17, 0.07),
		"bein_d": 0.075, "geweih": 0.62, "fell": Color("#8f6a48"), "hals_f": Color("#6f5038"), "bein": Color("#6f5038"),
		"spiegel": true, "takt": 0.86, "sprung": 0.16, "scheu": 11.0,
	},
	"wildschwein": {
		"h": 0.4, "lang": 0.62, "breit": 0.13, "rumpf": Vector3(0.23, 0.27, 0.5), "hals": 0.14, "hals_w": 0.15,
		"hals_d": 0.2, "kopf": Vector3(0.2, 0.2, 0.22), "schnauze": Vector3(0.11, 0.11, 0.2), "kopf_w": 0.45,
		"ohr": Vector2(0.09, 0.07), "ohr_w": 0.3, "bein_d": 0.07, "schwanz": "quaste", "schwanz_l": 0.2,
		"fell": Color("#574a40"), "bauch": Color("#463b33"), "bein": Color("#3f332b"), "nase": Color("#8a6a5c"),
		"hauer": true, "kamm": true, "w": 0.36, "gal": 0.65, "sprung": 0.05, "takt": 1.15, "aes": Vector2(0.62, 0.2), "sicher": -0.12,
		"wuehlt": true, "schwanz_flucht": 1.6, "scheu": 6.0,
	},
	"fuchs": {
		"h": 0.26, "lang": 0.36, "breit": 0.07, "rumpf": Vector3(0.1, 0.11, 0.28), "hals": 0.14, "hals_w": 0.75,
		"hals_d": 0.065, "kopf": Vector3(0.12, 0.1, 0.11), "schnauze": Vector3(0.05, 0.045, 0.1), "kopf_w": 0.2,
		"ohr": Vector2(0.09, 0.06), "ohr_w": 0.25, "bein_d": 0.035, "schwanz": "busch", "schwanz_l": 0.38,
		"fell": Color("#c96f35"), "bauch": Color("#efe6d6"), "bein": Color("#3d2e26"), "brust": true,
		"takt": 1.5, "sprung": 0.07, "schwanz_flucht": 0.45, "scheu": 8.0,
	},
	"ziege": {
		"lang": 0.52, "breit": 0.11, "rumpf": Vector3(0.18, 0.2, 0.4), "hals": 0.24, "hals_w": 1.1, "hals_d": 0.09,
		"kopf": Vector3(0.11, 0.13, 0.17), "schnauze": Vector3(0.07, 0.07, 0.09), "ohr": Vector2(0.09, 0.05),
		"ohr_w": 1.2, "bein_d": 0.055, "schwanz": "kurz", "fell": Color("#e6dfd0"), "bauch": Color("#d6cdbb"),
		"bein": Color("#a89d8a"), "hoerner": 0.24, "bart": true, "takt": 1.1, "scheu": 7.0,
	},
	"kuh": {
		"h": 0.72, "lang": 1.0, "breit": 0.2, "rumpf": Vector3(0.33, 0.36, 0.75), "hals": 0.34, "hals_w": 0.4,
		"hals_d": 0.18, "kopf": Vector3(0.22, 0.22, 0.26), "schnauze": Vector3(0.17, 0.14, 0.16), "kopf_w": 0.5,
		"ohr": Vector2(0.14, 0.08), "ohr_w": 1.35, "bein_d": 0.09, "schwanz": "quaste", "schwanz_l": 0.62,
		"fell": Color("#f0e8d8"), "bauch": Color("#e6dccb"), "bein": Color("#e0d6c4"), "schnauze_f": Color("#e2b3a6"),
		"nase": Color("#b98478"), "flecken": Color("#6a4630"), "hoerner": 0.13, "horn_art": "kurz", "euter": true,
		"w": 0.34, "gal": 0.5, "takt": 0.8, "sprung": 0.05, "kaut": true, "zahm": true, "scheu": 0.0, "aes": Vector2(1.25, -0.45),
	},
	"schwein": {
		"h": 0.32, "lang": 0.6, "breit": 0.13, "rumpf": Vector3(0.22, 0.23, 0.48), "hals": 0.12, "hals_w": 0.15,
		"hals_d": 0.18, "kopf": Vector3(0.18, 0.18, 0.2), "schnauze": Vector3(0.1, 0.09, 0.12), "kopf_w": 0.35,
		"ohr": Vector2(0.1, 0.09), "ohr_w": 0.5, "bein_d": 0.065, "schwanz": "ringel", "fell": Color("#e7b3a3"),
		"bauch": Color("#e9bfb0"), "bein": Color("#d9a394"), "nase": Color("#d08f84"), "w": 0.34, "gal": 0.55, "sprung": 0.04,
		"takt": 1.2, "aes": Vector2(0.6, 0.2), "sicher": -0.1, "wuehlt": true, "zahm": true, "scheu": 0.0,
	},
	"esel": {
		"h": 0.68, "lang": 0.7, "breit": 0.13, "rumpf": Vector3(0.2, 0.22, 0.5), "hals": 0.38, "hals_w": 0.9,
		"hals_d": 0.12, "kopf": Vector3(0.13, 0.15, 0.24), "schnauze": Vector3(0.1, 0.1, 0.14), "kopf_w": 0.55,
		"ohr": Vector2(0.24, 0.07), "ohr_w": 0.3, "bein_d": 0.06, "schwanz": "quaste", "schwanz_l": 0.45,
		"fell": Color("#8d8478"), "bauch": Color("#d9d2c4"), "bein": Color("#7a7268"), "schnauze_f": Color("#e4dccd"),
		"maehne": Color("#4a423b"), "gal": 0.68, "takt": 0.95, "sprung": 0.07, "zahm": true, "scheu": 0.0,
	},
	"kitz": {
		"h": 0.3, "lang": 0.28, "breit": 0.06, "rumpf": Vector3(0.085, 0.1, 0.2), "hals": 0.17, "hals_w": 1.05,
		"hals_d": 0.05, "kopf": Vector3(0.085, 0.09, 0.11), "schnauze": Vector3(0.048, 0.048, 0.06),
		"ohr": Vector2(0.075, 0.042), "bein_d": 0.032, "schwanz_l": 0.06, "fell": Color("#b5804f"),
		"tupfen": Color("#f0e4c8"), "spiegel": true, "heb": true, "sprung": 0.12, "takt": 1.35, "scheu": 10.0,
	},
	"frischling": {
		"h": 0.2, "lang": 0.3, "breit": 0.07, "rumpf": Vector3(0.105, 0.12, 0.23), "hals": 0.07, "hals_w": 0.15,
		"hals_d": 0.095, "kopf": Vector3(0.11, 0.11, 0.12), "schnauze": Vector3(0.06, 0.06, 0.09), "kopf_w": 0.4,
		"ohr": Vector2(0.05, 0.045), "ohr_w": 0.3, "bein_d": 0.038, "schwanz": "quaste", "schwanz_l": 0.09,
		"fell": Color("#a07a4e"), "bauch": Color("#8d6a44"), "bein": Color("#6f5438"), "nase": Color("#8a6a5c"),
		"streifen": Color("#e3cf9f"), "w": 0.36, "gal": 0.65, "sprung": 0.04, "takt": 1.7, "aes": Vector2(0.62, 0.2),
		"sicher": -0.12, "wuehlt": true, "schwanz_flucht": 1.6, "scheu": 6.0,
	},
	"dachs": {
		"h": 0.16, "lang": 0.36, "breit": 0.085, "rumpf": Vector3(0.135, 0.125, 0.3), "hals": 0.09, "hals_w": 0.15,
		"hals_d": 0.1, "kopf": Vector3(0.11, 0.095, 0.13), "schnauze": Vector3(0.05, 0.045, 0.09), "kopf_w": 0.3,
		"ohr": Vector2(0.035, 0.04), "ohr_w": 0.5, "bein_d": 0.045, "schwanz": "kurz", "schwanz_l": 0.1,
		"fell": Color("#9a958a"), "bauch": Color("#453f39"), "bein": Color("#3d3732"), "bein_o": Color("#4d463f"),
		"kopf_f": Color("#f3ecdc"), "streif": Color("#3d3732"), "schwanz_f": Color("#b9b3a6"), "w": 0.36, "gal": 0.6,
		"sprung": 0.03, "takt": 1.4, "aes": Vector2(0.55, 0.2), "sicher": -0.1, "wuehlt": true, "schwanz_flucht": 0.2,
		"scheu": 6.0,
	},
	"steinbock": {
		"h": 0.56, "lang": 0.6, "breit": 0.12, "rumpf": Vector3(0.2, 0.23, 0.46), "hals": 0.26, "hals_w": 1.0,
		"hals_d": 0.11, "kopf": Vector3(0.12, 0.14, 0.18), "schnauze": Vector3(0.075, 0.075, 0.1),
		"ohr": Vector2(0.08, 0.045), "ohr_w": 1.2, "bein_d": 0.062, "schwanz": "kurz", "fell": Color("#a48c6c"),
		"bauch": Color("#cdbd9d"), "bein": Color("#6f5c46"), "hoerner": 0.5, "horn_art": "sichel", "bart": true,
		"takt": 1.0, "sprung": 0.14, "scheu": 8.0,
	},
	"schaf": {
		"h": 0.36, "lang": 0.5, "breit": 0.12, "rumpf": Vector3(0.2, 0.21, 0.4), "hals": 0.2, "hals_w": 0.8,
		"hals_d": 0.1, "kopf": Vector3(0.115, 0.125, 0.16), "schnauze": Vector3(0.078, 0.075, 0.09), "kopf_w": 0.35,
		"ohr": Vector2(0.095, 0.05), "ohr_w": 1.4, "bein_d": 0.05, "schwanz_l": 0.11, "fell": Color("#f1ead6"),
		"bauch": Color("#e6dcc4"), "bein": Color("#4d4038"), "bein_o": Color("#584a41"), "kopf_f": Color("#4d4038"),
		"hals_f": Color("#e8dfc8"), "wolle": Color("#f1ead6"), "nase": Color("#2f2520"), "w": 0.4, "gal": 0.7,
		"sprung": 0.07, "takt": 1.05, "kaut": true, "zahm": true, "scheu": 0.0,
	},
	"widder": {
		"h": 0.4, "lang": 0.56, "breit": 0.13, "rumpf": Vector3(0.22, 0.23, 0.44), "hals": 0.22, "hals_w": 0.8,
		"hals_d": 0.12, "kopf": Vector3(0.13, 0.14, 0.18), "schnauze": Vector3(0.085, 0.085, 0.1), "kopf_w": 0.4,
		"ohr": Vector2(0.09, 0.05), "ohr_w": 1.5, "bein_d": 0.056, "schwanz_l": 0.12, "fell": Color("#ece4cf"),
		"bauch": Color("#e0d6bd"), "bein": Color("#4d4038"), "bein_o": Color("#584a41"), "kopf_f": Color("#4d4038"),
		"hals_f": Color("#e2d9c1"), "wolle": Color("#ece4cf"), "nase": Color("#2f2520"), "hoerner": 0.4,
		"horn_art": "schnecke", "w": 0.4, "gal": 0.7, "sprung": 0.07, "takt": 1.0, "kaut": true, "zahm": true, "scheu": 0.0,
	},
	"lamm": {
		"h": 0.25, "lang": 0.27, "breit": 0.075, "rumpf": Vector3(0.11, 0.12, 0.21), "hals": 0.13, "hals_w": 0.9,
		"hals_d": 0.06, "kopf": Vector3(0.085, 0.09, 0.105), "schnauze": Vector3(0.055, 0.052, 0.055), "kopf_w": 0.3,
		"ohr": Vector2(0.075, 0.04), "ohr_w": 1.3, "bein_d": 0.036, "schwanz_l": 0.09, "fell": Color("#f6f0df"),
		"bauch": Color("#ece3cd"), "bein": Color("#dccfb8"), "bein_o": Color("#efe7d2"), "kopf_f": Color("#f3ebd8"),
		"hals_f": Color("#efe7d2"), "wolle": Color("#f6f0df"), "nase": Color("#c99a8e"), "w": 0.42, "gal": 0.75,
		"sprung": 0.14, "takt": 1.45, "zahm": true, "scheu": 0.0,
	},
	"heidschnucke": {
		"h": 0.34, "lang": 0.46, "breit": 0.11, "rumpf": Vector3(0.19, 0.2, 0.38), "hals": 0.2, "hals_w": 0.85,
		"hals_d": 0.09, "kopf": Vector3(0.105, 0.115, 0.15), "schnauze": Vector3(0.07, 0.07, 0.085), "kopf_w": 0.35,
		"ohr": Vector2(0.08, 0.045), "ohr_w": 1.4, "bein_d": 0.046, "schwanz_l": 0.1, "fell": Color("#b5ada0"),
		"bauch": Color("#a39b8e"), "bein": Color("#2f2925"), "bein_o": Color("#3a332e"), "kopf_f": Color("#2f2925"),
		"hals_f": Color("#a8a093"), "wolle": Color("#b5ada0"), "nase": Color("#1f1a17"), "hoerner": 0.2, "w": 0.4,
		"gal": 0.7, "sprung": 0.08, "takt": 1.1, "kaut": true, "zahm": true, "scheu": 0.0,
	},
	"rind": {
		"h": 0.74, "lang": 1.0, "breit": 0.2, "rumpf": Vector3(0.34, 0.37, 0.76), "hals": 0.34, "hals_w": 0.4,
		"hals_d": 0.19, "kopf": Vector3(0.22, 0.22, 0.26), "schnauze": Vector3(0.17, 0.14, 0.16), "kopf_w": 0.5,
		"ohr": Vector2(0.14, 0.08), "ohr_w": 1.35, "bein_d": 0.09, "schwanz": "quaste", "schwanz_l": 0.62,
		"fell": Color("#a9673e"), "bauch": Color("#b87a4e"), "bein": Color("#8a5232"), "schnauze_f": Color("#e6d2b8"),
		"nase": Color("#b98478"), "hoerner": 0.34, "horn_art": "weit", "w": 0.34, "gal": 0.5, "takt": 0.8, "sprung": 0.05,
		"kaut": true, "zahm": true, "scheu": 0.0, "aes": Vector2(1.25, -0.45),
	},
	"kalb": {
		"h": 0.5, "lang": 0.56, "breit": 0.13, "rumpf": Vector3(0.19, 0.21, 0.42), "hals": 0.22, "hals_w": 0.55,
		"hals_d": 0.11, "kopf": Vector3(0.15, 0.155, 0.18), "schnauze": Vector3(0.11, 0.1, 0.1), "kopf_w": 0.45,
		"ohr": Vector2(0.11, 0.065), "ohr_w": 1.35, "bein_d": 0.065, "schwanz": "quaste", "schwanz_l": 0.38,
		"fell": Color("#f0e8d8"), "bauch": Color("#e6dccb"), "bein": Color("#e0d6c4"), "schnauze_f": Color("#e2b3a6"),
		"nase": Color("#b98478"), "flecken": Color("#6a4630"), "w": 0.38, "gal": 0.6, "takt": 1.05, "sprung": 0.08,
		"zahm": true, "scheu": 0.0,
	},
	"fohlen": {
		"h": 0.7, "lang": 0.56, "breit": 0.11, "rumpf": Vector3(0.15, 0.17, 0.38), "hals": 0.36, "hals_w": 1.0,
		"hals_d": 0.09, "kopf": Vector3(0.11, 0.125, 0.2), "schnauze": Vector3(0.082, 0.082, 0.11), "kopf_w": 0.55,
		"ohr": Vector2(0.1, 0.05), "ohr_w": 0.2, "bein_d": 0.052, "schwanz": "schweif", "schwanz_l": 0.3,
		"fell": Color("#946a48"), "bauch": Color("#8a6040"), "bein": Color("#5d4432"), "maehne": Color("#3d2f25"),
		"blesse": true, "takt": 1.0, "sprung": 0.12, "zahm": true, "scheu": 0.0,
	},
	"hund": {
		"h": 0.36, "lang": 0.44, "breit": 0.085, "rumpf": Vector3(0.125, 0.145, 0.3), "hals": 0.17, "hals_w": 0.85,
		"hals_d": 0.08, "kopf": Vector3(0.125, 0.115, 0.13), "schnauze": Vector3(0.062, 0.058, 0.11), "kopf_w": 0.25,
		"ohr": Vector2(0.075, 0.06), "ohr_w": 0.55, "bein_d": 0.042, "schwanz": "busch", "schwanz_l": 0.3,
		"fell": Color("#4f4138"), "bauch": Color("#efe6d6"), "bein": Color("#e9dfcd"), "brust": true, "blesse": true,
		"schnauze_f": Color("#efe6d6"), "takt": 1.4, "sprung": 0.08, "schwanz_flucht": 0.5, "zahm": true, "scheu": 0.0,
		"aes": Vector2(1.5, -0.5),
	},
	"katze": {
		"h": 0.16, "lang": 0.24, "breit": 0.045, "rumpf": Vector3(0.068, 0.078, 0.18), "hals": 0.07, "hals_w": 0.8,
		"hals_d": 0.05, "kopf": Vector3(0.095, 0.085, 0.085), "schnauze": Vector3(0.042, 0.036, 0.03), "kopf_w": 0.15,
		"ohr": Vector2(0.045, 0.045), "ohr_w": 0.25, "bein_d": 0.026, "schwanz": "lang", "schwanz_l": 0.22,
		"fell": Color("#c98f4a"), "bauch": Color("#efe6d6"), "bein": Color("#efe6d6"), "brust": true,
		"nase": Color("#c98a80"), "takt": 1.6, "sprung": 0.05, "schwanz_flucht": 0.3, "zahm": true, "scheu": 0.0,
		"aes": Vector2(1.4, -0.5),
	},
	"pferd": {
		"h": 0.95, "lang": 0.95, "breit": 0.16, "rumpf": Vector3(0.25, 0.28, 0.66), "hals": 0.55, "hals_w": 0.9,
		"hals_d": 0.15, "kopf": Vector3(0.15, 0.17, 0.3), "schnauze": Vector3(0.11, 0.11, 0.18), "kopf_w": 0.6,
		"ohr": Vector2(0.12, 0.06), "ohr_w": 0.2, "bein_d": 0.075, "schwanz": "schweif", "schwanz_l": 0.7,
		"fell": Color("#7a5236"), "bauch": Color("#74492f"), "bein": Color("#4a3426"), "maehne": Color("#2e241d"),
		"blesse": true, "takt": 0.82, "sprung": 0.12, "zahm": true, "scheu": 0.0,
	},
	# Runde 3: mehr Vieh für den Hof, dazu Hirschkuh und Wolf.
	"hausziege": {
		"h": 0.44, "lang": 0.5, "breit": 0.11, "rumpf": Vector3(0.18, 0.2, 0.39), "hals": 0.23, "hals_w": 1.05,
		"hals_d": 0.085, "kopf": Vector3(0.11, 0.125, 0.165), "schnauze": Vector3(0.068, 0.068, 0.09),
		"ohr": Vector2(0.1, 0.05), "ohr_w": 1.35, "bein_d": 0.052, "schwanz": "kurz", "fell": Color("#b98a5c"),
		"bauch": Color("#ead9bd"), "bein": Color("#6f5038"), "bein_o": Color("#a87a50"), "schnauze_f": Color("#ead9bd"),
		"flecken": Color("#f0e6d2"), "hoerner": 0.14, "bart": true, "euter": true, "takt": 1.1, "kaut": true,
		"zahm": true, "scheu": 0.0,
	},
	"ziegenbock": {
		"h": 0.5, "lang": 0.56, "breit": 0.12, "rumpf": Vector3(0.2, 0.22, 0.43), "hals": 0.26, "hals_w": 1.05,
		"hals_d": 0.11, "kopf": Vector3(0.12, 0.14, 0.18), "schnauze": Vector3(0.075, 0.075, 0.1),
		"ohr": Vector2(0.1, 0.05), "ohr_w": 1.35, "bein_d": 0.058, "schwanz": "kurz", "fell": Color("#5d4a3c"),
		"bauch": Color("#8a735c"), "bein": Color("#3a2e27"), "hals_f": Color("#4a3a30"), "schnauze_f": Color("#cdbd9d"),
		"hoerner": 0.26, "horn_art": "sichel", "bart": true, "takt": 1.0, "zahm": true, "scheu": 0.0,
	},
	"zicklein": {
		"h": 0.27, "lang": 0.27, "breit": 0.065, "rumpf": Vector3(0.095, 0.105, 0.2), "hals": 0.14, "hals_w": 1.1,
		"hals_d": 0.05, "kopf": Vector3(0.08, 0.088, 0.105), "schnauze": Vector3(0.05, 0.05, 0.055),
		"ohr": Vector2(0.075, 0.04), "ohr_w": 1.3, "bein_d": 0.032, "schwanz": "kurz", "schwanz_l": 0.06,
		"fell": Color("#c9a273"), "bauch": Color("#efe2c8"), "bein": Color("#8a6a4a"), "schnauze_f": Color("#efe2c8"),
		"flecken": Color("#f3ead6"), "w": 0.42, "gal": 0.75, "sprung": 0.15, "takt": 1.5, "zahm": true, "scheu": 0.0,
	},
	"ferkel": {
		"h": 0.17, "lang": 0.29, "breit": 0.07, "rumpf": Vector3(0.105, 0.11, 0.23), "hals": 0.06, "hals_w": 0.15,
		"hals_d": 0.09, "kopf": Vector3(0.1, 0.1, 0.11), "schnauze": Vector3(0.055, 0.05, 0.06), "kopf_w": 0.3,
		"ohr": Vector2(0.055, 0.05), "ohr_w": 0.5, "bein_d": 0.036, "schwanz": "ringel", "fell": Color("#efc2b3"),
		"bauch": Color("#f1cdbf"), "bein": Color("#e2b0a1"), "nase": Color("#d99a8f"), "w": 0.36, "gal": 0.6,
		"sprung": 0.05, "takt": 1.75, "aes": Vector2(0.6, 0.2), "sicher": -0.1, "wuehlt": true, "zahm": true, "scheu": 0.0,
	},
	"ochse": {
		"h": 0.78, "lang": 1.06, "breit": 0.22, "rumpf": Vector3(0.37, 0.4, 0.8), "hals": 0.34, "hals_w": 0.35,
		"hals_d": 0.23, "kopf": Vector3(0.24, 0.24, 0.28), "schnauze": Vector3(0.18, 0.15, 0.17), "kopf_w": 0.5,
		"ohr": Vector2(0.14, 0.08), "ohr_w": 1.35, "bein_d": 0.1, "schwanz": "quaste", "schwanz_l": 0.66,
		"fell": Color("#cfc4b0"), "bauch": Color("#ddd3c0"), "bein": Color("#a89c88"), "hals_f": Color("#b3a793"),
		"schnauze_f": Color("#4a413a"), "nase": Color("#3a322d"), "hoerner": 0.4, "horn_art": "weit", "w": 0.32,
		"gal": 0.46, "takt": 0.74, "sprung": 0.04, "kaut": true, "zahm": true, "scheu": 0.0, "aes": Vector2(1.2, -0.45),
	},
	"pony": {
		"h": 0.62, "lang": 0.72, "breit": 0.15, "rumpf": Vector3(0.24, 0.25, 0.52), "hals": 0.38, "hals_w": 0.85,
		"hals_d": 0.15, "kopf": Vector3(0.14, 0.155, 0.24), "schnauze": Vector3(0.105, 0.105, 0.14), "kopf_w": 0.6,
		"ohr": Vector2(0.085, 0.05), "ohr_w": 0.2, "bein_d": 0.07, "schwanz": "schweif", "schwanz_l": 0.52,
		"fell": Color("#c9a877"), "bauch": Color("#d6ba8d"), "bein": Color("#a88a5f"), "maehne": Color("#f0e4c8"),
		"schwanz_f": Color("#f0e4c8"), "schnauze_f": Color("#8a7458"), "takt": 0.95, "sprung": 0.09, "zahm": true,
		"scheu": 0.0,
	},
	"hirschkuh": {
		"h": 0.76, "lang": 0.72, "breit": 0.13, "rumpf": Vector3(0.21, 0.24, 0.54), "hals": 0.46, "hals_d": 0.1,
		"kopf": Vector3(0.14, 0.15, 0.22), "schnauze": Vector3(0.088, 0.088, 0.15), "ohr": Vector2(0.17, 0.07),
		"bein_d": 0.066, "fell": Color("#a37a52"), "bauch": Color("#d6c09a"), "bein": Color("#7a5a40"),
		"spiegel": true, "heb": true, "takt": 0.9, "sprung": 0.15, "scheu": 11.0,
	},
	"wolf": {
		"h": 0.44, "lang": 0.54, "breit": 0.095, "rumpf": Vector3(0.14, 0.165, 0.36), "hals": 0.2, "hals_w": 0.6,
		"hals_d": 0.1, "kopf": Vector3(0.14, 0.125, 0.15), "schnauze": Vector3(0.068, 0.062, 0.14), "kopf_w": 0.3,
		"ohr": Vector2(0.085, 0.06), "ohr_w": 0.3, "bein_d": 0.046, "schwanz": "busch", "schwanz_l": 0.36,
		"fell": Color("#8f8a80"), "bauch": Color("#ddd6c8"), "bein": Color("#b3ab9c"), "bein_o": Color("#989286"),
		"hals_f": Color("#7d786f"), "schnauze_f": Color("#ddd6c8"), "schwanz_f": Color("#6f6a62"), "brust": true,
		"takt": 1.35, "sprung": 0.09, "schwanz_flucht": 0.3, "scheu": 12.0, "aes": Vector2(1.5, -0.5),
	},
}

static var _arten := {}
static var _netze := {}


## Alle Werte einer Art (Grundwerte + eigene).
static func art(name: String) -> Dictionary:
	if _arten.has(name):
		return _arten[name]
	var a := GRUND.duplicate()
	a.merge(ARTEN[name], true)
	a["name"] = name
	if a.aes == null:
		a.aes = Vector2(float(a.hals_w) + 1.12, -0.55)
	_arten[name] = a
	return a


static func rig(name: String) -> Dictionary:
	var a := art(name)
	return FigRig.neu("tier_" + name, gelenke(a), NAMEN, pose.bind(a))


static func tempo(name: String, nr: int) -> float:
	return float(TEMPO[nr]) * float(art(name).takt)


## Weg je Durchlauf (0 = Tätigkeit am Ort).
static func schritt(name: String, nr: int) -> float:
	var a := art(name)
	if nr == GEHEN:
		return 4.0 * float(a.h) * sin(float(a.w))
	if nr == FLIEHEN:
		return 6.4 * float(a.h) * sin(float(a.gal))
	return 0.0


## Schulterhöhe (für Abstände und Kamera).
static func hoehe(name: String) -> float:
	var a := art(name)
	return _mitte(a) + float((a.rumpf as Vector3).y)


## Länge von der Nase bis zum Schwanz.
static func laenge(name: String) -> float:
	var a := art(name)
	return float((a.rumpf as Vector3).z) * 2.0 + float(a.hals) * cos(float(a.hals_w)) + float((a.kopf as Vector3).z)


static func v(x: float, y := 0.0, z := 0.0) -> Vector3:
	return Vector3(x, y, z)


static func _mitte(a: Dictionary) -> float:
	return float(a.h) + float((a.rumpf as Vector3).y) * 0.45


static func _hals_fuss(a: Dictionary) -> Vector3:
	var r: Vector3 = a.rumpf
	return Vector3(0, _mitte(a) + r.y * 0.3, r.z * 0.72)


static func _kopf_punkt(a: Dictionary) -> Vector3:
	var w: float = a.hals_w
	return _hals_fuss(a) + Vector3(0, sin(w), cos(w)) * float(a.hals)


static func gelenke(a: Dictionary) -> Array:
	var h: float = a.h
	var r: Vector3 = a.rumpf
	var b: float = a.breit
	var zv: float = float(a.lang) * 0.5
	var kopf: Vector3 = a.kopf
	return [
		["wurzel", -1, Vector3.ZERO],
		["rumpf", 0, Vector3(0, _mitte(a), 0)],
		["hals", 1, _hals_fuss(a)],
		["kopf", 2, _kopf_punkt(a)],
		["bein_vl", 0, Vector3(b, h, zv)],
		["bein_vr", 0, Vector3(-b, h, zv)],
		["bein_hl", 0, Vector3(b, h, -zv)],
		["bein_hr", 0, Vector3(-b, h, -zv)],
		["schwanz", 1, Vector3(0, _mitte(a) + r.y * 0.4, -r.z * 0.9)],
		["lauf_vl", VL, Vector3(b, h * 0.5, zv)],
		["lauf_vr", VR, Vector3(-b, h * 0.5, zv)],
		["lauf_hl", HL, Vector3(b, h * 0.5, -zv)],
		["lauf_hr", HR, Vector3(-b, h * 0.5, -zv)],
		["ohren", KOPF, _kopf_punkt(a) + Vector3(0, kopf.y * 0.45, 0)],
	]


# --- Tätigkeiten --------------------------------------------------------------------

static func pose(nr: int, t: float, p: FigRig.Pose, a: Dictionary) -> void:
	var s := FigRig.s(t)
	var k := FigRig.c(t)
	var h: float = a.h
	var zuck := FigRig.s(t * 5.0) * FigRig.puls(t, 0.3, 0.38, 0.5)
	var wedel := FigRig.s(t * 6.0) * FigRig.puls(t, 0.55, 0.7, 0.95)
	match nr:
		STEHEN:
			# Atmet, verlagert das Gewicht und entlastet dabei einen Hinterlauf, sieht sich um, schüttelt kurz den
			# Kopf, die Ohren spielen, der Schwanz schlägt.
			var schau := FigRig.puls(t, 0.08, 0.2, 0.4) - 0.6 * FigRig.puls(t, 0.62, 0.72, 0.9)
			var entlast := FigRig.puls(t, 0.42, 0.52, 0.96)
			var schuettel := FigRig.s(t * 9.0) * FigRig.puls(t, 0.44, 0.48, 0.56)
			p.d[HALS] = v(0.04 * s + 0.05 * entlast, 0.26 * schau)
			p.d[KOPF] = v(0.03 * FigRig.s(t * 2.0), 0.12 * schau, 0.16 * schuettel)
			p.d[OHREN] = v(-0.1 * FigRig.puls(t, 0.44, 0.48, 0.58), 0, 0.3 * zuck + 0.22 * FigRig.s(t * 7.0) * FigRig.puls(t, 0.7, 0.76, 0.86))
			p.d[SCHWANZ] = v(0.12 * FigRig.puls(t, 0.55, 0.62, 0.9), 0.6 * wedel + 0.4 * FigRig.s(t * 4.0) * FigRig.puls(t, 0.05, 0.12, 0.3))
			p.d[RUMPF] = v(0.01 * s, 0, 0.03 * entlast)
			p.d[HR].x = -0.16 * entlast
			p.d[HR2].x = 0.42 * entlast
		GEHEN:
			var w: float = a.w
			p.d[VL].x = -w * s
			p.d[HR].x = -w * s
			p.d[VR].x = w * s
			p.d[HL].x = w * s
			# Der Lauf knickt in der ersten Hälfte des Vorschwungs (Bein noch hinten); danach streckt er sich,
			# sonst tauchte der Huf unter den Boden.
			var knick := maxf(0.0, -FigRig.s(t * 2.0))
			var a_hoch := knick if k > 0.0 else 0.0
			var b_hoch := knick if k < 0.0 else 0.0
			p.d[VL2].x = 0.95 * a_hoch
			p.d[HR2].x = 0.75 * a_hoch
			p.d[VR2].x = 0.95 * b_hoch
			p.d[HL2].x = 0.75 * b_hoch
			p.ort.y = -h * (1.0 - cos(w * s))
			# Rumpf wiegt und dreht leicht mit den Schultern, der Kopf nickt je Schritt und gleicht das Wiegen aus,
			# Ohren und Schwanz schwingen nach.
			p.d[RUMPF] = v(0.012 * FigRig.c(t * 2.0), 0.03 * s, 0.026 * k)
			p.d[HALS] = v(0.1 + 0.07 * FigRig.c(t * 2.0), -0.03 * s)
			p.d[KOPF].x = -0.05 * FigRig.c(t * 2.0 - 0.6)
			p.d[OHREN].x = -0.08 * FigRig.c(t * 2.0 - 1.0)
			p.d[SCHWANZ] = v(0.05 * FigRig.c(t * 2.0), 0.26 * FigRig.s(t - 0.5))
		AESEN:
			var aes: Vector2 = a.aes
			var rupf := FigRig.s(t * 5.0)
			p.d[RUMPF].x = 0.05
			p.d[HALS] = v(aes.x + 0.05 * rupf, 0.22 * s)
			p.d[KOPF].x = aes.y + 0.1 * rupf
			if a.wuehlt:
				# Wühlen: der Rüssel schiebt in langen Zügen durch den Boden.
				p.d[KOPF].x += 0.22 * FigRig.s(t * 3.0)
				p.d[HALS].y = 0.3 * s
			p.d[VL].x = -0.12
			p.d[VR].x = 0.07
			p.d[SCHWANZ].y = 0.6 * wedel
			p.d[OHREN].z = 0.25 * zuck
			p.ort.y = -h * (1.0 - cos(0.12))
		SICHERN:
			# Kopf hoch, lauscht, schaut ruckartig nach links und rechts.
			var blick := FigRig.puls(t, 0.1, 0.18, 0.45) - FigRig.puls(t, 0.55, 0.63, 0.9)
			p.d[HALS] = v(float(a.sicher), 0.55 * blick)
			p.d[KOPF] = v(-0.06, 0.3 * blick)
			p.d[OHREN] = v(0.12, 0, 0.35 * FigRig.s(t * 4.0) * FigRig.puls(t, 0.45, 0.5, 0.6))
			p.d[SCHWANZ].x = 0.5 * FigRig.puls(t, 0.2, 0.26, 0.4)
			if a.heb:
				var heb := FigRig.puls(t, 0.04, 0.16, 0.96)
				p.d[VL].x = -0.55 * heb
				p.d[VL2].x = 1.25 * heb
		LIEGEN:
			p.ort.y = -(h - 0.5 * float((a.rumpf as Vector3).y))
			p.d[VL].x = -1.35
			p.d[VR].x = -1.35
			p.d[VL2].x = 2.7
			p.d[VR2].x = 2.7
			p.d[HL].x = -1.45
			p.d[HR].x = -1.45
			p.d[HL2].x = 2.5
			p.d[HR2].x = 2.5
			p.d[RUMPF] = v(0.01 * s, 0, 0.04)
			p.d[HALS] = v(0.12 + 0.03 * s, 0.3 * FigRig.puls(t, 0.2, 0.4, 0.7))
			p.d[OHREN].z = 0.3 * zuck + 0.2 * FigRig.s(t * 7.0) * FigRig.puls(t, 0.75, 0.8, 0.9)
			p.d[SCHWANZ].y = 0.5 * wedel
			p.ort.y += h * 0.008 * s
			if a.kaut:
				p.d[KOPF].z = 0.09 * FigRig.s(t * 6.0)
		FLIEHEN:
			var g: float = a.gal
			var phasen := [[VL, VL2, 0.0], [VR, VR2, 0.08], [HL, HL2, 0.3], [HR, HR2, 0.38]]
			for e in phasen:
				p.d[e[0]].x = -g * FigRig.s(t + float(e[2]))
				var knick := 1.1 if int(e[0]) == VL or int(e[0]) == VR else 0.7
				p.d[e[1]].x = knick * maxf(0.0, FigRig.c(t + float(e[2])))
			p.d[RUMPF].x = 0.11 * FigRig.c(t + 0.1)
			p.ort.y = float(a.sprung) * maxf(0.0, FigRig.s(t + 0.6)) - h * (1.0 - cos(g * 0.62))
			p.d[HALS].x = 0.22 + 0.09 * k
			p.d[KOPF].x = -0.15
			p.d[OHREN].x = -0.75
			p.d[SCHWANZ].x = float(a.schwanz_flucht)


# --- Mesh ---------------------------------------------------------------------------

static func netz(name: String) -> ArrayMesh:
	if _netze.has(name):
		return _netze[name]
	var a := art(name)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: float = a.h
	var r: Vector3 = a.rumpf
	var zv: float = float(a.lang) * 0.5
	var yb := _mitte(a)
	var fell: Color = a.fell
	var bauch: Color = a.bauch
	var st3 := N.MASKE_STOFF
	# Rumpf mit Brust und Kruppe, heller Bauch
	N.teil(st, N.ball(1.0, 7, 4), N.at(0, yb, 0, Vector3.ZERO, r), fell, RUMPF, st3)
	N.teil(st, N.ball(1.0, 6, 3), N.at(0, yb + r.y * 0.06, zv * 0.8, Vector3.ZERO, Vector3(r.x * 1.02, r.y * 0.98, r.z * 0.5)), fell.darkened(0.04), RUMPF, st3)
	N.teil(st, N.ball(1.0, 6, 3), N.at(0, yb + r.y * 0.04, -zv * 0.85, Vector3.ZERO, Vector3(r.x * 1.04, r.y * 0.96, r.z * 0.48)), fell.darkened(0.07), RUMPF, st3)
	N.teil(st, N.ball(1.0, 6, 3), N.at(0, yb - r.y * 0.2, 0, Vector3.ZERO, Vector3(r.x * 0.86, r.y * 0.86, r.z * 0.9)), bauch, RUMPF)
	if a.spiegel:
		N.teil(st, N.ball(1.0, 5, 3), N.at(0, yb + r.y * 0.05, -r.z * 0.86, Vector3.ZERO, Vector3(r.x * 0.72, r.y * 0.62, r.z * 0.24)), WEISS, RUMPF)
	if a.brust:
		N.teil(st, N.ball(1.0, 5, 3), N.at(0, yb - r.y * 0.1, r.z * 0.8, Vector3.ZERO, Vector3(r.x * 0.78, r.y * 0.8, r.z * 0.3)), WEISS, RUMPF)
	if a.kamm:
		N.teil(st, N.box(0.05, r.y * 0.3, r.z * 1.3), N.at(0, yb + r.y * 0.98, r.z * 0.12, Vector3(-0.06, 0, 0)), fell.darkened(0.3), RUMPF)
	if a.euter:
		N.teil(st, N.ball(1.0, 5, 3), N.at(0, yb - r.y * 0.95, -zv * 0.6, Vector3.ZERO, Vector3(r.x * 0.45, r.y * 0.32, r.z * 0.24)), Color("#e2b3a6"), RUMPF)
	if a.flecken != null:
		var fl: Color = a.flecken
		var orte := [[1.0, 0.2, 0.42, 0.34], [-1.0, 0.3, -0.1, 0.4], [1.0, 0.1, -0.55, 0.3], [-1.0, 0.05, 0.6, 0.26]]
		for o in orte:
			var gr: float = o[3]
			N.teil(st, N.ball(1.0, 6, 3), N.at(float(o[0]) * r.x * 0.5, yb + r.y * float(o[1]), r.z * float(o[2]), Vector3.ZERO, Vector3(r.x * 0.58, r.y * (0.5 + gr), r.z * gr)), fl, RUMPF, st3)
	if a.wolle != null:
		# Wollballen rings um den Rumpf, jede etwas anders getönt.
		var wo: Color = a.wolle
		var ballen := [[0.0, 0.34, 0.5, 0.62], [0.0, 0.4, -0.52, 0.64], [0.0, 0.5, 0.0, 0.66], [0.5, 0.12, 0.05, 0.62],
			[-0.5, 0.12, 0.05, 0.62], [0.42, -0.05, -0.55, 0.52], [-0.42, -0.05, -0.55, 0.52], [0.4, 0.0, 0.58, 0.5],
			[-0.4, 0.0, 0.58, 0.5]]
		for i in ballen.size():
			var e: Array = ballen[i]
			var gr2: float = e[3]
			N.teil(st, N.ball(1.0, 5, 2), N.at(float(e[0]) * r.x, yb + float(e[1]) * r.y, float(e[2]) * r.z, Vector3(0, 0.6 * i, 0), Vector3(r.x * gr2 * 1.08, r.y * gr2, r.z * gr2 * 0.74)), wo.darkened(0.035 * (i % 3)), RUMPF, st3)
	if a.streifen != null:
		for side in [1.0, -1.0]:
			for fz in [-0.5, 0.0, 0.5]:
				for fx in [0.25, 0.62]:
					var ort := _auf_rumpf(r, yb, float(side) * fx, fz)
					N.teil(st, N.box(r.x * 0.16, r.y * 0.1, r.z * 0.44), N.at(ort.x, ort.y, ort.z, Vector3(0, 0, -0.7 * fx * float(side))), a.streifen, RUMPF)
	if a.tupfen != null:
		var punkte := [[0.3, 0.45], [0.55, 0.1], [0.28, -0.15], [0.6, -0.45], [0.25, -0.6], [0.5, 0.6]]
		for side in [1.0, -1.0]:
			for e in punkte:
				var ort := _auf_rumpf(r, yb, float(side) * float(e[0]), float(e[1]) * float(side))
				N.teil(st, N.ball(1.0, 4, 1), N.at(ort.x, ort.y, ort.z, Vector3.ZERO, Vector3(r.x * 0.16, r.y * 0.07, r.x * 0.16)), a.tupfen, RUMPF)
	_beine(st, a)
	_hals_kopf(st, a)
	_schwanz(st, a)
	st.generate_normals()
	var mesh := st.commit()
	var weit := maxf(h + r.z, 1.0) * 1.9
	mesh.custom_aabb = AABB(Vector3(-weit, -0.4, -weit), Vector3(weit * 2.0, weit * 2.0 + 0.6, weit * 2.0))
	_netze[name] = mesh
	return mesh


## Punkt auf der Oberseite des Rumpfs (fx, fz = Anteil der Halbachsen).
static func _auf_rumpf(r: Vector3, yb: float, fx: float, fz: float) -> Vector3:
	return Vector3(fx * r.x, yb + r.y * sqrt(maxf(0.03, 1.0 - fx * fx - fz * fz)), fz * r.z)


## Gebogenes Horn aus kurzen Stücken: beginnt mit der Neigung `w` und krümmt sich je Stück um `kruemm`.
static func _horn(st: SurfaceTool, kxf: Transform3D, fuss: Vector3, s: float, lang: float, dick: float, w: float, kruemm: float, seit: float, n: int, seit_kruemm := 0.0) -> void:
	var p := fuss
	N.ohne_deckel = true
	for i in n:
		var b := Basis.from_euler(Vector3(w, 0, seit * s))
		var seg := lang / n
		var d0 := dick * (1.0 - 0.7 * i / n)
		var d1 := dick * (1.0 - 0.7 * (i + 1) / n)
		N.teil(st, N.cyl(d1, d0, seg * 1.12, 5), kxf * Transform3D(b, p + b * Vector3(0, seg * 0.5, 0)), HORN.darkened(0.3 - 0.05 * i), KOPF)
		p += b * Vector3(0, seg, 0)
		w += kruemm
		seit += seit_kruemm
	N.ohne_deckel = false


static func _beine(st: SurfaceTool, a: Dictionary) -> void:
	var h: float = a.h
	var d: float = a.bein_d
	var zv: float = float(a.lang) * 0.5
	var fell: Color = a.fell
	var bein: Color = a.bein
	var huf := minf(0.07, h * 0.1)
	var liste := [[1.0, zv, VL, VL2, 1.0], [-1.0, zv, VR, VR2, 1.0], [1.0, -zv, HL, HL2, 1.35], [-1.0, -zv, HR, HR2, 1.35]]
	for e in liste:
		var x: float = float(e[0]) * float(a.breit)
		var z: float = e[1]
		var dick: float = e[4]
		# Beine als verjüngte Säulen statt Kästen: oben kräftig (hinten mit Keule), zum Huf hin schlank.
		var oben: Color = a.bein_o if a.bein_o != null else fell.darkened(0.08)
		N.teil(st, N.cyl(d * 0.84, d * 0.6, h * 0.5 + 0.06, 5), N.at(x, h * 0.75 + 0.02, z, Vector3.ZERO, Vector3(1.0, 1.0, dick)), oben, e[2], N.MASKE_STOFF)
		# Schulter vorn, Keule hinten: Das Bein wächst aus dem Rumpf, statt als Stab darunter zu stecken.
		var vorn: bool = z > 0.0
		N.teil(st, N.ball(1.0, 5, 3), N.at(x * 0.92, h * 0.9, z + (0.0 if vorn else d * 0.3), Vector3.ZERO, Vector3(d * 1.12, h * 0.25, d * (1.45 if vorn else 2.0))), oben, e[2], N.MASKE_STOFF)
		# Knie bzw. Sprunggelenk als kleiner Knoten.
		N.teil(st, N.ball(1.0, 4, 2), N.at(x, h * 0.5, z - (0.0 if vorn else d * 0.14), Vector3.ZERO, Vector3(d * 0.68, d * 0.74, d * 0.76)), bein.lerp(oben, 0.5), e[3])
		N.teil(st, N.cyl(d * 0.58, d * 0.46, h * 0.5 - huf + 0.01, 5), N.at(x, h * 0.25 + huf * 0.5, z), bein, e[3])
		N.teil(st, N.cyl(d * 0.52, d * 0.7, huf, 5), N.at(x, huf * 0.5, z + d * 0.08), HUF, e[3])


static func _hals_kopf(st: SurfaceTool, a: Dictionary) -> void:
	var rumpf_f: Color = a.fell
	var hals_f: Color = a.hals_f if a.hals_f != null else rumpf_f.darkened(0.05)
	var fell: Color = a.kopf_f if a.kopf_f != null else rumpf_f
	var hf := _hals_fuss(a)
	var kp := _kopf_punkt(a)
	var hw: float = a.hals_w
	var hd: float = a.hals_d
	var richtung := Vector3(0, sin(hw), cos(hw))
	var fuss := hf - richtung * hd * 0.9
	var lang := (kp - fuss).length() + hd * 0.4
	N.teil(st, N.cyl(hd * 0.78, hd * 1.12, lang, 6), N.at(0, 0, 0, Vector3(PI * 0.5 - hw, 0, 0)).translated(fuss + richtung * lang * 0.5), hals_f, HALS, N.MASKE_STOFF)
	# Runder Halsansatz: verdeckt die Naht, wenn der Hals sich senkt oder dreht.
	N.teil(st, N.ball(1.0, 5, 3), N.at(hf.x, hf.y - hd * 0.15, hf.z - hd * 0.1, Vector3.ZERO, Vector3(hd * 1.22, hd * 1.3, hd * 1.3)), hals_f, HALS, N.MASKE_STOFF)
	var kopf: Vector3 = a.kopf
	var schn: Vector3 = a.schnauze
	var kxf := Transform3D(Basis.from_euler(Vector3(float(a.kopf_w), 0, 0)), kp)
	var schn_f: Color = a.schnauze_f if a.schnauze_f != null else fell.lightened(0.12)
	# Kopf als facettierter Ballen, Schnauze als verjüngter Kegelstumpf (weicher und freundlicher als Kästen).
	N.teil(st, N.ball(1.0, 6, 3), kxf * N.at(0, 0, kopf.z * 0.28, Vector3.ZERO, Vector3(kopf.x * 0.6, kopf.y * 0.6, kopf.z * 0.62)), fell.lightened(0.03), KOPF, N.MASKE_STOFF)
	var sz := kopf.z * 0.78 + schn.z * 0.5 - 0.01
	var sy := -(kopf.y - schn.y) * 0.5
	N.teil(st, N.cyl(schn.x * 0.44, schn.x * 0.6, schn.z * 1.2, 5), kxf * N.at(0, sy, sz, Vector3(PI * 0.5, 0, 0), Vector3(1.0, 1.0, schn.y / maxf(0.001, schn.x))), schn_f, KOPF)
	N.teil(st, N.box(schn.x * 0.6, schn.y * 0.42, 0.02), kxf * N.at(0, sy + schn.y * 0.16, sz + schn.z * 0.6), a.nase, KOPF)
	if a.wolle != null:
		N.teil(st, N.ball(1.0, 5, 3), kxf * N.at(0, kopf.y * 0.42, kopf.z * 0.05, Vector3.ZERO, Vector3(kopf.x * 0.56, kopf.y * 0.4, kopf.z * 0.5)), a.wolle, KOPF, N.MASKE_STOFF)
	if a.streif != null:
		for side in [1.0, -1.0]:
			N.teil(st, N.box(kopf.x * 0.2, kopf.y * 0.34, kopf.z * 0.95 + schn.z * 0.8), kxf * N.at(float(side) * kopf.x * 0.4, kopf.y * 0.2, kopf.z * 0.42 + schn.z * 0.3, Vector3(0.2, 0.16 * float(side), 0)), a.streif, KOPF)
	if a.blesse:
		N.teil(st, N.box(kopf.x * 0.36, 0.012, kopf.z * 0.9 + schn.z * 0.7), kxf * N.at(0, kopf.y * 0.56, kopf.z * 0.5, Vector3(0.12, 0, 0)), WEISS, KOPF)
	if a.bart:
		N.teil(st, N.box(0.03, 0.09, 0.035), kxf * N.at(0, sy - schn.y * 0.5 - 0.04, sz - schn.z * 0.2), fell.darkened(0.12), KOPF)
	if a.maehne != null:
		N.teil(st, N.box(0.045, lang * 0.95, hd * 0.75), N.at(0, 0, 0, Vector3(PI * 0.5 - hw, 0, 0)).translated(fuss + richtung * lang * 0.52 + Vector3(0, cos(hw), -sin(hw)) * hd * 0.85), a.maehne, HALS)
		N.teil(st, N.box(kopf.x * 0.5, 0.04, kopf.z * 0.5), kxf * N.at(0, kopf.y * 0.52, kopf.z * 0.12), a.maehne, KOPF)
	for side in [1.0, -1.0]:
		var s: float = side
		# Auge als kleine Kuppe mit Glanzpunkt.
		var ag := kopf.y * 0.125
		N.teil(st, N.ball(1.0, 5, 2), kxf * N.at(s * kopf.x * 0.56, kopf.y * 0.14, kopf.z * 0.42, Vector3.ZERO, Vector3(ag * 0.5, ag, ag)), AUGE, KOPF)
		N.teil(st, N.box(ag * 0.22, ag * 0.5, ag * 0.5), kxf * N.at(s * (kopf.x * 0.56 + ag * 0.42), kopf.y * 0.14 + ag * 0.34, kopf.z * 0.42 + ag * 0.34), WEISS, KOPF)
		# Ohr als spitzes Blatt (unten schmal, in der Mitte am breitesten), innen heller.
		var ohr: Vector2 = a.ohr
		var ow: float = a.ohr_w
		var oxf := kxf * N.at(s * (kopf.x * 0.4 + sin(ow) * ohr.x * 0.5), kopf.y * 0.42 + cos(ow) * ohr.x * 0.5, 0.0, Vector3(0, 0, -ow * s))
		var ohr_f := fell.darkened(0.12)
		N.ohne_deckel = true
		N.teil(st, N.cyl(ohr.y * 0.56, ohr.y * 0.3, ohr.x * 0.38, 4), oxf * N.at(0, -ohr.x * 0.31, 0, Vector3.ZERO, Vector3(1.0, 1.0, 0.42)), ohr_f, OHREN, N.MASKE_STOFF)
		N.teil(st, N.cyl(ohr.y * 0.06, ohr.y * 0.56, ohr.x * 0.62, 4), oxf * N.at(0, ohr.x * 0.19, 0, Vector3.ZERO, Vector3(1.0, 1.0, 0.42)), ohr_f, OHREN, N.MASKE_STOFF)
		N.ohne_deckel = false
		N.teil(st, N.box(ohr.y * 0.42, ohr.x * 0.5, 0.006), oxf * N.at(0, -ohr.x * 0.02, ohr.y * 0.2), fell.lightened(0.28), OHREN)
		if a.hauer:
			N.teil(st, N.box(0.022, 0.07, 0.022), kxf * N.at(s * schn.x * 0.52, sy + schn.y * 0.1, sz + schn.z * 0.18, Vector3(-0.3, 0, -0.3 * s)), HORN.lightened(0.3), KOPF)
		var g: float = a.geweih
		if g > 0.0:
			var dg := 0.014 + 0.035 * g
			var fuss_g := Vector3(s * kopf.x * 0.3, kopf.y * 0.48, kopf.z * 0.1)
			var stange := Basis.from_euler(Vector3(-0.5, 0, -0.42 * s))
			N.teil(st, N.cyl(dg * 0.36, dg * 0.66, g, 5), kxf * Transform3D(stange, fuss_g + stange * Vector3(0, g * 0.5, 0)), HORN.darkened(0.28), KOPF)
			var enden := [[0.18, 0.32, 1.25], [0.52, 0.3, 1.05], [0.95, 0.26, 0.7]] if g > 0.3 else [[0.5, 0.42, 1.1]]
			for e in enden:
				var ast := Basis.from_euler(Vector3(-0.5 + float(e[2]), 0, -0.3 * s))
				var ab: Vector3 = fuss_g + stange * Vector3(0, g * float(e[0]), 0)
				N.teil(st, N.cyl(dg * 0.12, dg * 0.48, g * float(e[1]), 4), kxf * Transform3D(ast, ab + ast * Vector3(0, g * float(e[1]) * 0.5, 0)), HORN.darkened(0.2), KOPF)
		var ho: float = a.hoerner
		if ho > 0.0:
			var fuss_h := Vector3(s * kopf.x * 0.26, kopf.y * 0.48, kopf.z * 0.12)
			if a.horn_art == "sichel":
				# Steinbock: lang nach hinten geschwungen.
				_horn(st, kxf, fuss_h, s, ho, 0.02 + ho * 0.055, -0.15, -0.36, -0.16, 5)
			elif a.horn_art == "weit":
				# Rind: erst zur Seite, dann nach oben.
				_horn(st, kxf, fuss_h + Vector3(s * kopf.x * 0.12, -kopf.y * 0.06, 0), s, ho, 0.018 + ho * 0.06, -0.15, 0.0, -1.45, 4, 0.4)
			elif a.horn_art == "schnecke":
				# Widder: nach hinten, unten herum und wieder nach vorn.
				_horn(st, kxf, fuss_h + Vector3(s * kopf.x * 0.14, -kopf.y * 0.06, 0), s, ho * 1.5, 0.022 + ho * 0.075, -1.2, -1.15, -0.3, 5)
			elif a.horn_art == "kurz":
				var quer := Basis.from_euler(Vector3(0.2, 0, -1.0 * s))
				N.teil(st, N.box(0.035, ho, 0.035), kxf * Transform3D(quer, fuss_h + quer * Vector3(0, ho * 0.5, 0)), HORN, KOPF)
			else:
				# Bogen aus zwei Stücken: erst hoch, dann nach hinten.
				var eins := Basis.from_euler(Vector3(-0.8, 0, -0.1 * s))
				var zwei := Basis.from_euler(Vector3(-1.75, 0, -0.16 * s))
				var knick: Vector3 = fuss_h + eins * Vector3(0, ho * 0.55, 0)
				N.teil(st, N.box(0.04, ho * 0.6, 0.045), kxf * Transform3D(eins, fuss_h + eins * Vector3(0, ho * 0.28, 0)), HORN.darkened(0.25), KOPF)
				N.teil(st, N.box(0.03, ho * 0.55, 0.035), kxf * Transform3D(zwei, knick + zwei * Vector3(0, ho * 0.25, 0)), HORN.darkened(0.15), KOPF)


static func _schwanz(st: SurfaceTool, a: Dictionary) -> void:
	var r: Vector3 = a.rumpf
	var fuss := Vector3(0, _mitte(a) + r.y * 0.4, -r.z * 0.9)
	var fell: Color = a.fell
	var farbe: Color = a.schwanz_f if a.schwanz_f != null else fell.darkened(0.1)
	var l: float = a.schwanz_l
	match str(a.schwanz):
		"stummel":
			N.teil(st, N.ball(1.0, 5, 2), N.at(fuss.x, fuss.y - l * 0.3, fuss.z - l * 0.3, Vector3.ZERO, Vector3(l * 0.5, l * 0.7, l * 0.5)), WEISS if a.spiegel else farbe, SCHWANZ)
		"kurz":
			N.teil(st, N.box(0.045, l, 0.035), N.at(fuss.x, fuss.y + l * 0.3, fuss.z - l * 0.25, Vector3(-0.7, 0, 0)), farbe, SCHWANZ, N.MASKE_STOFF)
		"lang":
			# Dünner Katzenschwanz: schräg nach hinten oben, die Spitze steht hoch.
			var b1 := Basis.from_euler(Vector3(-1.0, 0, 0))
			var b2 := Basis.from_euler(Vector3(-0.25, 0, 0))
			var mitte: Vector3 = fuss + b1 * Vector3(0, l * 0.6, 0)
			N.teil(st, N.cyl(0.013, 0.017, l * 0.62, 5), Transform3D(b1, fuss + b1 * Vector3(0, l * 0.3, 0)), fell, SCHWANZ, N.MASKE_STOFF)
			N.teil(st, N.cyl(0.009, 0.013, l * 0.42, 5), Transform3D(b2, mitte + b2 * Vector3(0, l * 0.2, 0)), farbe, SCHWANZ, N.MASKE_STOFF)
		"busch":
			# Nach hinten unten, zur Spitze dicker, weiße Spitze.
			var neig := -(PI * 0.5 + 0.42)
			var achse := Basis.from_euler(Vector3(neig, 0, 0)) * Vector3.UP
			var dicke := r.x * 0.8
			N.teil(st, N.cyl(dicke, dicke * 0.5, l * 0.8, 6), N.at(0, 0, 0, Vector3(neig, 0, 0)).translated(fuss + achse * l * 0.4), fell, SCHWANZ, N.MASKE_STOFF)
			N.teil(st, N.ball(1.0, 6, 3), N.at(0, 0, 0, Vector3(neig, 0, 0), Vector3(dicke, l * 0.22, dicke)).translated(fuss + achse * l * 0.82), WEISS, SCHWANZ)
		"quaste":
			N.teil(st, N.box(0.03, l * 0.75, 0.03), N.at(fuss.x, fuss.y - l * 0.36, fuss.z - 0.03), farbe, SCHWANZ)
			N.teil(st, N.box(0.06, l * 0.28, 0.05), N.at(fuss.x, fuss.y - l * 0.86, fuss.z - 0.03), fell.darkened(0.45), SCHWANZ)
		"schweif":
			var mf: Color = a.maehne if a.maehne != null else farbe
			N.teil(st, N.box(0.1, l, 0.08), N.at(fuss.x, fuss.y - l * 0.46, fuss.z - 0.07, Vector3(0.16, 0, 0)), mf, SCHWANZ)
		"ringel":
			N.teil(st, N.box(0.03, 0.03, 0.08), N.at(fuss.x, fuss.y, fuss.z - 0.03), farbe, SCHWANZ)
			N.teil(st, N.box(0.03, 0.07, 0.03), N.at(fuss.x, fuss.y + 0.03, fuss.z - 0.08), farbe, SCHWANZ)
