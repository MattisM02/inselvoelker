extends RefCounted
## Größere Vögel der Tier-Bibliothek: Steinadler, Bussard, Krähe, Taube, Rebhuhn, Fasan, Storch, Ente, Erpel, Gans,
## Huhn, Hahn, Reiher, Kranich, Schwan, Küken, Eule, Elster, Spatz, Amsel, Auerhahn, Falke.
## (Den kleinen Singvogel gibt es schon in der Figuren-Bibliothek, fig_tiere.gd.)
## Ein Körperbau, ein Satz Tätigkeiten; jede Art ist eine Zeile Maße und Farben (ARTEN).
## Die Flügel sind ausgebreitet gebaut; die Posen am Boden legen sie an.
## Vorzeichen: Rumpf/Kopf x > 0 = senken, Bein x < 0 = nach vorn, Flügel z = Schlag (links +, rechts -).

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const N = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")

const NAMEN: Array = ["stehen", "picken", "gehen", "fliegen", "gleiten", "flattern", "schwimmen"]
const STEHEN := 0
const PICKEN := 1
const GEHEN := 2
const FLIEGEN := 3
const GLEITEN := 4
const FLATTERN := 5
const SCHWIMMEN := 6
## Takt am Boden mal `takt` der Art; fliegen = `schlag`, gleiten bleibt.
const TEMPO: Array = [2.0, 4.6, 9.0, 22.0, 2.0, 20.0, 2.4]
const RUHE: Array = [STEHEN, PICKEN, PICKEN]
const GANG := GEHEN
const FLUCHT := FLIEGEN
const WACH := STEHEN
const LUFT := true

const WURZEL := 0
const RUMPF := 1
const KOPF := 2
const FL_L := 3
const FL_R := 4
const SP_L := 5
const SP_R := 6
const SCHWANZ := 7
const BEIN_L := 8
const BEIN_R := 9

const AUGE := Color("#2a211c")
const KAMM := Color("#c4473a")

## rl = Rumpflänge, rd = Rumpfradius, spann = Länge eines Flügels, tiefe = Flügeltiefe, bein = Beinlänge,
## hals = Höhe des Kopfs über dem Rumpf, kopf = Kopfradius, schnabel = Länge, schwanz = Länge und Breite,
## schwanz_w = Aufrichtung, gang = Weg je Schrittpaar, schlag = Flügelschläge (rad/s), flug = Tempo im Flug (m/s),
## gleit = Tempo im Gleiten (m/s), flughoehe = von bis, fliegt = flieht fliegend (sonst flatternd zu Fuß),
## kreist = lebt in der Luft und zieht Kreise, aufrecht = wie steil der Rumpf am Boden steht.
const GRUND := {
	"rl": 0.42, "rd": 0.085, "spann": 0.42, "tiefe": 0.2, "bein": 0.07, "hals": 0.07, "kopf": 0.055, "schnabel": 0.06,
	"schwanz": Vector2(0.16, 0.1), "schwanz_w": 0.0, "ruecken": Color("#34323a"), "bauch": Color("#3f3d45"),
	"fluegel": Color("#2c2a31"), "kopf_f": null, "schnabel_f": Color("#2a2729"), "bein_f": Color("#2a2729"),
	"schwanz_f": null, "kamm": 0.0, "finger": false, "haken": false, "gang": 0.2, "schlag": 22.0, "flug": 6.0,
	"gleit": 6.0, "flughoehe": Vector2(3.5, 6.0), "fliegt": true, "kreist": false, "takt": 1.0, "scheu": 7.0,
	"aufrecht": 0.3,
	"zahm": false,
	# platt = breiter Entenschnabel, innen = Farbe des inneren Flügels (sonst fluegel), ring = heller Halsring.
	"platt": false, "innen": null, "ring": null,
	# schwimmt = liegt auf dem Wasser, wo das Leben Wasser kennt (tier_leben.wasser).
	"schwimmt": false,
}

const ARTEN := {
	"kraehe": {},
	"steinadler": {
		"rl": 0.8, "rd": 0.17, "spann": 1.0, "tiefe": 0.42, "bein": 0.16, "hals": 0.14, "kopf": 0.095, "schnabel": 0.1,
		"schwanz": Vector2(0.32, 0.3), "ruecken": Color("#5a4130"), "bauch": Color("#6b4f38"), "fluegel": Color("#4a3628"),
		"kopf_f": Color("#c49a52"), "schnabel_f": Color("#e0b548"), "bein_f": Color("#e0b548"),
		"schwanz_f": Color("#3d2d22"), "finger": true, "haken": true, "gang": 0.3, "schlag": 13.0, "flug": 9.0,
		"gleit": 7.5, "flughoehe": Vector2(7.0, 10.0), "kreist": true, "takt": 0.7, "scheu": 0.0, "aufrecht": 0.85,
	},
	"rebhuhn": {
		"rl": 0.3, "rd": 0.095, "spann": 0.22, "tiefe": 0.13, "bein": 0.05, "hals": 0.05, "kopf": 0.042,
		"schnabel": 0.022, "schwanz": Vector2(0.07, 0.09), "ruecken": Color("#9a7b5a"), "bauch": Color("#b9b0a2"),
		"fluegel": Color("#8a6a4c"), "kopf_f": Color("#c9793f"), "schnabel_f": Color("#d8c9a6"),
		"bein_f": Color("#b9a58a"), "schwanz_f": Color("#a5562f"), "gang": 0.16, "schlag": 34.0, "flug": 7.0,
		"flughoehe": Vector2(1.4, 2.4), "takt": 1.2, "scheu": 5.0, "aufrecht": 0.1,
	},
	"bussard": {
		"rl": 0.52, "rd": 0.115, "spann": 0.64, "tiefe": 0.3, "bein": 0.1, "hals": 0.09, "kopf": 0.07, "schnabel": 0.06,
		"schwanz": Vector2(0.22, 0.22), "ruecken": Color("#7a5c40"), "bauch": Color("#d9c7a3"), "fluegel": Color("#6a4e36"),
		"innen": Color("#b99a72"), "kopf_f": Color("#8a6a4a"), "schnabel_f": Color("#e0b548"), "bein_f": Color("#e0b548"),
		"schwanz_f": Color("#a5764a"), "finger": true, "haken": true, "gang": 0.24, "schlag": 15.0, "flug": 8.0,
		"gleit": 6.5, "flughoehe": Vector2(5.0, 7.5), "kreist": true, "takt": 0.8, "scheu": 0.0, "aufrecht": 0.8,
	},
	"taube": {
		"rl": 0.3, "rd": 0.085, "spann": 0.3, "tiefe": 0.15, "bein": 0.045, "hals": 0.06, "kopf": 0.042,
		"schnabel": 0.026, "schwanz": Vector2(0.11, 0.09), "ruecken": Color("#a3abb5"), "bauch": Color("#c3c8cf"),
		"fluegel": Color("#8f98a3"), "kopf_f": Color("#8a93a0"), "schnabel_f": Color("#d8c9b6"),
		"bein_f": Color("#c9736a"), "schwanz_f": Color("#6f7782"), "ring": Color("#9ab5a3"), "gang": 0.15,
		"schlag": 28.0, "flug": 7.0, "flughoehe": Vector2(3.0, 5.0), "takt": 1.2, "scheu": 3.0, "aufrecht": 0.2,
	},
	"fasan": {
		"rl": 0.46, "rd": 0.105, "spann": 0.3, "tiefe": 0.17, "bein": 0.09, "hals": 0.11, "kopf": 0.046,
		"schnabel": 0.03, "schwanz": Vector2(0.46, 0.06), "schwanz_w": 0.22, "ruecken": Color("#b0683a"),
		"bauch": Color("#9a5630"), "fluegel": Color("#a97a4c"), "kopf_f": Color("#2f5145"),
		"schnabel_f": Color("#e3d6b0"), "bein_f": Color("#8f7f6c"), "schwanz_f": Color("#c49a5c"),
		"ring": Color("#f3ecdc"), "kamm": 0.25, "gang": 0.22, "schlag": 30.0, "flug": 7.5,
		"flughoehe": Vector2(1.6, 3.0), "takt": 1.0, "scheu": 6.0, "aufrecht": 0.25,
	},
	"storch": {
		"rl": 0.56, "rd": 0.12, "spann": 0.84, "tiefe": 0.3, "bein": 0.44, "hals": 0.3, "kopf": 0.055,
		"schnabel": 0.17, "schwanz": Vector2(0.16, 0.14), "ruecken": Color("#f1ebde"), "bauch": Color("#f4efe4"),
		"fluegel": Color("#34313a"), "innen": Color("#eee7d8"), "kopf_f": Color("#f1ebde"),
		"schnabel_f": Color("#d0583f"), "bein_f": Color("#d0583f"), "schwanz_f": Color("#3d3a42"), "finger": true,
		"gang": 0.5, "schlag": 10.0, "flug": 8.0, "gleit": 7.0, "flughoehe": Vector2(5.0, 8.0), "takt": 0.6,
		"scheu": 9.0, "aufrecht": 0.4,
	},
	"ente": {
		"schwimmt": true,
		"rl": 0.4, "rd": 0.105, "spann": 0.3, "tiefe": 0.16, "bein": 0.05, "hals": 0.1, "kopf": 0.05, "schnabel": 0.055,
		"schwanz": Vector2(0.1, 0.1), "schwanz_w": 0.35, "ruecken": Color("#9a7a55"), "bauch": Color("#c9b08a"),
		"fluegel": Color("#7d6244"), "kopf_f": Color("#a98a62"), "schnabel_f": Color("#d99a3a"),
		"bein_f": Color("#d9853a"), "platt": true, "gang": 0.13, "schlag": 26.0, "flug": 7.0,
		"flughoehe": Vector2(2.5, 4.5), "takt": 1.0, "scheu": 4.0, "aufrecht": 0.15,
	},
	"erpel": {
		"schwimmt": true,
		"rl": 0.42, "rd": 0.11, "spann": 0.32, "tiefe": 0.17, "bein": 0.05, "hals": 0.11, "kopf": 0.052,
		"schnabel": 0.058, "schwanz": Vector2(0.1, 0.1), "schwanz_w": 0.5, "ruecken": Color("#b9b4a8"),
		"bauch": Color("#d9d3c5"), "fluegel": Color("#8f8a80"), "kopf_f": Color("#3f6a4c"),
		"schnabel_f": Color("#e0c048"), "bein_f": Color("#d9853a"), "schwanz_f": Color("#3a3438"),
		"ring": Color("#f3ecdc"), "platt": true, "gang": 0.13, "schlag": 26.0, "flug": 7.0,
		"flughoehe": Vector2(2.5, 4.5), "takt": 1.0, "scheu": 4.0, "aufrecht": 0.15,
	},
	"gans": {
		"schwimmt": true,
		"rl": 0.6, "rd": 0.15, "spann": 0.46, "tiefe": 0.24, "bein": 0.12, "hals": 0.27, "kopf": 0.062,
		"schnabel": 0.07, "schwanz": Vector2(0.14, 0.14), "schwanz_w": 0.3, "ruecken": Color("#efe8da"),
		"bauch": Color("#f4efe4"), "fluegel": Color("#ddd4c2"), "schnabel_f": Color("#e09a3a"),
		"bein_f": Color("#e09a3a"), "platt": true, "gang": 0.26, "fliegt": false, "takt": 0.85, "scheu": 2.5,
		"aufrecht": 0.4,
	},
	"huhn": {
		"rl": 0.36, "rd": 0.12, "spann": 0.2, "tiefe": 0.17, "bein": 0.1, "hals": 0.13, "kopf": 0.055,
		"schnabel": 0.032, "schwanz": Vector2(0.15, 0.12), "schwanz_w": 0.9, "ruecken": Color("#ece2cf"),
		"bauch": Color("#e2d7c2"), "fluegel": Color("#ddd1bb"), "schnabel_f": Color("#e0b548"),
		"bein_f": Color("#e0b548"), "kamm": 0.6, "gang": 0.2, "fliegt": false, "scheu": 2.2, "aufrecht": 0.2,
	},
	"hahn": {
		"rl": 0.4, "rd": 0.125, "spann": 0.22, "tiefe": 0.18, "bein": 0.12, "hals": 0.17, "kopf": 0.06,
		"schnabel": 0.035, "schwanz": Vector2(0.27, 0.13), "schwanz_w": 1.15, "ruecken": Color("#b0612f"),
		"bauch": Color("#8a4a2a"), "fluegel": Color("#9a5329"), "kopf_f": Color("#d9a441"),
		"schnabel_f": Color("#e0b548"), "bein_f": Color("#e0b548"), "schwanz_f": Color("#2f4a3a"), "kamm": 1.0,
		"gang": 0.22, "fliegt": false, "scheu": 2.2, "aufrecht": 0.35,
	},
	# Runde 3: Wasservögel, Küken, Singvögel, Eule, Auerhahn, Falke.
	"reiher": {
		"rl": 0.54, "rd": 0.105, "spann": 0.8, "tiefe": 0.3, "bein": 0.4, "hals": 0.32, "kopf": 0.052,
		"schnabel": 0.15, "schwanz": Vector2(0.14, 0.12), "ruecken": Color("#a3abb2"), "bauch": Color("#e4e3dc"),
		"fluegel": Color("#6f7882"), "innen": Color("#a3abb2"), "kopf_f": Color("#ecebe4"),
		"schnabel_f": Color("#d9a94a"), "bein_f": Color("#a3976c"), "schwanz_f": Color("#7d8690"),
		"ring": Color("#5a626c"), "finger": true, "gang": 0.44, "schlag": 9.0, "flug": 7.5, "gleit": 6.5,
		"flughoehe": Vector2(4.0, 7.0), "takt": 0.45, "scheu": 10.0, "aufrecht": 0.5,
	},
	"kranich": {
		"rl": 0.6, "rd": 0.125, "spann": 0.9, "tiefe": 0.32, "bein": 0.48, "hals": 0.36, "kopf": 0.055,
		"schnabel": 0.1, "schwanz": Vector2(0.24, 0.2), "schwanz_w": -0.35, "ruecken": Color("#b3b6b4"),
		"bauch": Color("#c3c6c3"), "fluegel": Color("#8f9494"), "innen": Color("#b3b6b4"), "kopf_f": Color("#45454a"),
		"schnabel_f": Color("#cfc7a8"), "bein_f": Color("#45454a"), "schwanz_f": Color("#4d4d52"),
		"ring": Color("#ecebe4"), "kamm": 0.18, "finger": true, "gang": 0.5, "schlag": 9.5, "flug": 8.0, "gleit": 7.0,
		"flughoehe": Vector2(5.0, 8.0), "takt": 0.6, "scheu": 11.0, "aufrecht": 0.4,
	},
	"schwan": {
		"schwimmt": true,
		"rl": 0.8, "rd": 0.17, "spann": 0.7, "tiefe": 0.32, "bein": 0.1, "hals": 0.58, "kopf": 0.06,
		"schnabel": 0.085, "schwanz": Vector2(0.16, 0.16), "schwanz_w": 0.4, "ruecken": Color("#f3efe6"),
		"bauch": Color("#f6f3ec"), "fluegel": Color("#e9e4d8"), "schnabel_f": Color("#e0863a"),
		"bein_f": Color("#4a4540"), "platt": true, "gang": 0.26, "fliegt": false, "takt": 0.7, "scheu": 3.0,
		"aufrecht": 0.12,
	},
	"kueken": {
		"rl": 0.11, "rd": 0.045, "spann": 0.045, "tiefe": 0.05, "bein": 0.03, "hals": 0.03, "kopf": 0.034,
		"schnabel": 0.012, "schwanz": Vector2(0.02, 0.03), "schwanz_w": 0.6, "ruecken": Color("#ecd27a"),
		"bauch": Color("#f1dc92"), "fluegel": Color("#e2c468"), "schnabel_f": Color("#e09a3a"),
		"bein_f": Color("#e09a3a"), "gang": 0.07, "fliegt": false, "takt": 1.6, "scheu": 1.5, "aufrecht": 0.25,
	},
	"eule": {
		"rl": 0.38, "rd": 0.125, "spann": 0.56, "tiefe": 0.3, "bein": 0.06, "hals": 0.07, "kopf": 0.1,
		"schnabel": 0.028, "schwanz": Vector2(0.14, 0.16), "ruecken": Color("#8a6e50"), "bauch": Color("#d6c4a0"),
		"fluegel": Color("#7a6046"), "innen": Color("#c9b48c"), "kopf_f": Color("#b99c74"),
		"schnabel_f": Color("#d8c48a"), "bein_f": Color("#c9b48c"), "schwanz_f": Color("#6a523c"), "haken": true,
		"gang": 0.12, "schlag": 11.0, "flug": 5.5, "gleit": 5.0, "flughoehe": Vector2(2.5, 4.5), "takt": 0.5,
		"scheu": 6.0, "aufrecht": 0.95,
	},
	"elster": {
		"rl": 0.28, "rd": 0.072, "spann": 0.3, "tiefe": 0.15, "bein": 0.06, "hals": 0.055, "kopf": 0.046,
		"schnabel": 0.04, "schwanz": Vector2(0.27, 0.06), "schwanz_w": 0.12, "ruecken": Color("#2f3138"),
		"bauch": Color("#f1ebde"), "fluegel": Color("#33485a"), "innen": Color("#f1ebde"),
		"kopf_f": Color("#2a2b31"), "schwanz_f": Color("#2f4a45"), "gang": 0.18, "schlag": 24.0, "flug": 6.0,
		"flughoehe": Vector2(2.5, 4.5), "takt": 1.15, "scheu": 6.0, "aufrecht": 0.3,
	},
	"spatz": {
		"rl": 0.12, "rd": 0.042, "spann": 0.11, "tiefe": 0.07, "bein": 0.025, "hals": 0.025, "kopf": 0.03,
		"schnabel": 0.013, "schwanz": Vector2(0.05, 0.035), "ruecken": Color("#9a7450"), "bauch": Color("#d3c8b4"),
		"fluegel": Color("#7d5c40"), "kopf_f": Color("#8a8078"), "schnabel_f": Color("#4a4038"),
		"bein_f": Color("#b9967a"), "schwanz_f": Color("#6f5440"), "gang": 0.07, "schlag": 40.0, "flug": 6.0,
		"flughoehe": Vector2(1.5, 3.0), "takt": 1.5, "scheu": 3.0, "aufrecht": 0.3,
	},
	"amsel": {
		"rl": 0.2, "rd": 0.058, "spann": 0.19, "tiefe": 0.11, "bein": 0.045, "hals": 0.04, "kopf": 0.038,
		"schnabel": 0.026, "schwanz": Vector2(0.11, 0.055), "schwanz_w": 0.25, "ruecken": Color("#2e2c2e"),
		"bauch": Color("#363335"), "fluegel": Color("#29272a"), "schnabel_f": Color("#e09a3a"),
		"bein_f": Color("#5a4a3c"), "gang": 0.12, "schlag": 30.0, "flug": 6.0, "flughoehe": Vector2(1.5, 3.5),
		"takt": 1.3, "scheu": 4.0, "aufrecht": 0.3,
	},
	"auerhahn": {
		"rl": 0.58, "rd": 0.165, "spann": 0.42, "tiefe": 0.24, "bein": 0.13, "hals": 0.17, "kopf": 0.068,
		"schnabel": 0.045, "schwanz": Vector2(0.3, 0.36), "schwanz_w": 1.05, "ruecken": Color("#3f4247"),
		"bauch": Color("#2f4a45"), "fluegel": Color("#5d4937"), "kopf_f": Color("#35383d"),
		"schnabel_f": Color("#ddd3b6"), "bein_f": Color("#6f6558"), "schwanz_f": Color("#2c2e33"), "kamm": 0.2,
		"gang": 0.26, "schlag": 24.0, "flug": 7.0, "flughoehe": Vector2(1.6, 3.0), "takt": 0.8, "scheu": 8.0,
		"aufrecht": 0.45,
	},
	"falke": {
		"rl": 0.3, "rd": 0.068, "spann": 0.37, "tiefe": 0.15, "bein": 0.055, "hals": 0.05, "kopf": 0.046,
		"schnabel": 0.03, "schwanz": Vector2(0.17, 0.1), "ruecken": Color("#b0703f"), "bauch": Color("#e3d0a8"),
		"fluegel": Color("#a5683a"), "innen": Color("#dcc8a0"), "kopf_f": Color("#8f9aa3"),
		"schnabel_f": Color("#e0b548"), "bein_f": Color("#e0b548"), "schwanz_f": Color("#8f9aa3"), "haken": true,
		"gang": 0.14, "schlag": 20.0, "flug": 8.0, "gleit": 5.5, "flughoehe": Vector2(4.0, 6.0), "kreist": true,
		"takt": 0.9, "scheu": 0.0, "aufrecht": 0.8,
	},
}

static var _arten := {}
static var _netze := {}


static func art(name: String) -> Dictionary:
	if _arten.has(name):
		return _arten[name]
	var a := GRUND.duplicate()
	a.merge(ARTEN[name], true)
	a["name"] = name
	# Am Boden fliehende Arten flattern, statt aufzufliegen.
	a["flucht"] = FLIEGEN if a.fliegt else FLATTERN
	_arten[name] = a
	return a


static func rig(name: String) -> Dictionary:
	var a := art(name)
	return FigRig.neu("tier_" + name, gelenke(a), NAMEN, pose.bind(a))


static func tempo(name: String, nr: int) -> float:
	var a := art(name)
	if nr == FLIEGEN:
		return float(a.schlag)
	if nr == GLEITEN:
		return float(TEMPO[nr])
	return float(TEMPO[nr]) * float(a.takt)


## Weg je Durchlauf, so gewählt, dass Tempo mal Weg die Geschwindigkeit der Art ergibt.
static func schritt(name: String, nr: int) -> float:
	var a := art(name)
	match nr:
		GEHEN:
			return float(a.gang)
		FLIEGEN:
			return float(a.flug) * TAU / tempo(name, nr)
		GLEITEN:
			return float(a.gleit) * TAU / tempo(name, nr)
		FLATTERN:
			return float(a.gang) * 3.0
		SCHWIMMEN:
			# Ruhiges Paddeln mit etwa 0,35 m/s.
			return 0.35 * TAU / tempo(name, nr)
	return 0.0


static func hoehe(name: String) -> float:
	var a := art(name)
	return _mitte(a) + float(a.hals) + float(a.kopf)


static func laenge(name: String) -> float:
	var a := art(name)
	return float(a.rl) + float((a.schwanz as Vector2).x) + float(a.schnabel)


static func v(x: float, y := 0.0, z := 0.0) -> Vector3:
	return Vector3(x, y, z)


static func _mitte(a: Dictionary) -> float:
	return float(a.bein) + float(a.rd) * 0.8


static func _schulter(a: Dictionary) -> Vector3:
	return Vector3(float(a.rd) * 0.55, _mitte(a) + float(a.rd) * 0.4, float(a.rl) * 0.08)


static func gelenke(a: Dictionary) -> Array:
	var rl: float = a.rl
	var rd: float = a.rd
	var hb := _mitte(a)
	var sch := _schulter(a)
	var halb: float = float(a.spann) * 0.5
	return [
		["wurzel", -1, Vector3(0, hb, 0)],
		["rumpf", 0, Vector3(0, hb, 0)],
		["kopf", RUMPF, Vector3(0, hb + rd * 0.45, rl * 0.3)],
		["fluegel_l", RUMPF, sch],
		["fluegel_r", RUMPF, Vector3(-sch.x, sch.y, sch.z)],
		["spitze_l", FL_L, sch + Vector3(halb, 0, 0)],
		["spitze_r", FL_R, Vector3(-sch.x - halb, sch.y, sch.z)],
		["schwanz", RUMPF, Vector3(0, hb + rd * 0.1, -rl * 0.42)],
		["bein_l", 0, Vector3(rd * 0.42, float(a.bein), 0)],
		["bein_r", 0, Vector3(-rd * 0.42, float(a.bein), 0)],
	]


# --- Tätigkeiten --------------------------------------------------------------------

## Flügel anlegen (auf = 0) bis halb geöffnet (auf = 1).
static func _anlegen(p: FigRig.Pose, auf := 0.0) -> void:
	var z := lerpf(1.42, 0.5, auf)
	var dach := lerpf(0.95, 0.0, auf)
	p.d[FL_L] = v(dach, z, lerpf(-0.1, 0.25, auf))
	p.d[FL_R] = v(dach, -z, lerpf(0.1, -0.25, auf))
	p.d[SP_L] = v(0, lerpf(0.12, 0.1, auf), 0)
	p.d[SP_R] = v(0, lerpf(-0.12, -0.1, auf), 0)


static func pose(nr: int, t: float, p: FigRig.Pose, a: Dictionary) -> void:
	var s := FigRig.s(t)
	var bein: float = a.bein
	var rd: float = a.rd
	var steil: float = a.aufrecht
	match nr:
		STEHEN:
			_anlegen(p)
			# Der Kopf ruckt von Blick zu Blick.
			var ruck := smoothstep(0.08, 0.16, t) - 2.0 * smoothstep(0.38, 0.52, t) + smoothstep(0.78, 0.86, t)
			p.d[RUMPF].x = -steil
			p.d[KOPF] = v(steil * 0.85 + 0.2 * FigRig.puls(t, 0.6, 0.64, 0.74), 0.8 * ruck)
			p.d[SCHWANZ] = v(-0.35 * FigRig.puls(t, 0.2, 0.24, 0.34), 0.35 * FigRig.s(t * 8.0) * FigRig.puls(t, 0.9, 0.93, 0.99))
			# Schüttelt kurz das Gefieder: die Flügel lüften sich einen Augenblick.
			var luft := FigRig.puls(t, 0.56, 0.6, 0.68)
			p.d[FL_L].z += 0.22 * luft
			p.d[FL_R].z -= 0.22 * luft
		PICKEN:
			_anlegen(p)
			var pick := FigRig.puls(t, 0.08, 0.16, 0.26) + FigRig.puls(t, 0.3, 0.38, 0.48) + FigRig.puls(t, 0.52, 0.6, 0.72)
			p.d[RUMPF].x = -steil + (0.8 + steil) * pick
			p.d[KOPF] = v(steil * 0.85 * (1.0 - pick) + 0.45 * pick, 0.6 * FigRig.puls(t, 0.76, 0.82, 0.96))
			p.d[SCHWANZ].x = -0.3 * pick
		GEHEN:
			_anlegen(p)
			var w := 0.5
			p.d[BEIN_L].x = -w * s
			p.d[BEIN_R].x = w * s
			p.ort.y = -bein * (1.0 - cos(w * s))
			# Der Kopf nickt bei jedem Schritt vor und zurück, der Rumpf wiegt.
			p.d[KOPF].x = steil * 0.6 + 0.2 * FigRig.s(t * 2.0)
			p.d[RUMPF] = v(-steil * 0.7 + 0.05 * FigRig.c(t * 2.0), 0, 0.07 * s)
			p.d[SCHWANZ].y = 0.15 * s
		FLIEGEN:
			var spitze := FigRig.s(t - 0.16)
			p.d[RUMPF].x = 0.18
			p.d[KOPF].x = -0.18
			p.d[FL_L].z = 0.9 * s + 0.1
			p.d[FL_R].z = -0.9 * s - 0.1
			p.d[SP_L].z = 0.6 * spitze
			p.d[SP_R].z = -0.6 * spitze
			p.d[BEIN_L].x = 1.35
			p.d[BEIN_R].x = 1.35
			p.d[SCHWANZ].x = 0.15 * s
			p.ort.y = -rd * 0.3 * s
		GLEITEN:
			p.d[RUMPF].x = 0.12
			p.d[KOPF] = v(0.1, 0.35 * FigRig.puls(t, 0.2, 0.3, 0.5) - 0.35 * FigRig.puls(t, 0.6, 0.7, 0.9))
			p.d[WURZEL].z = 0.07 * s
			p.d[FL_L].z = 0.16 + 0.04 * FigRig.s(t * 2.0)
			p.d[FL_R].z = -0.16 - 0.04 * FigRig.s(t * 2.0)
			p.d[SP_L].z = 0.14
			p.d[SP_R].z = -0.14
			p.d[BEIN_L].x = 1.35
			p.d[BEIN_R].x = 1.35
			p.d[SCHWANZ] = v(-0.05, 0.14 * s)
		FLATTERN:
			# Rennt mit halb offenen, schlagenden Flügeln.
			_anlegen(p, 0.75)
			var schlag := FigRig.s(t * 2.0)
			p.d[FL_L].z += 0.55 * schlag
			p.d[FL_R].z -= 0.55 * schlag
			p.d[BEIN_L].x = -0.75 * s
			p.d[BEIN_R].x = 0.75 * s
			p.d[RUMPF].x = 0.22
			p.d[KOPF].x = -0.2
			p.ort.y = rd * 0.35 * absf(s) - bein * 0.12
			p.d[SCHWANZ].x = 0.2 * schlag
		SCHWIMMEN:
			# Liegt bis zum Bauch im Wasser (das Leben stellt das Tier auf die Wasserhöhe), wiegt sich sacht,
			# sieht sich um und wackelt ab und zu mit dem Schwanz.
			_anlegen(p)
			var blick := FigRig.puls(t, 0.12, 0.22, 0.42) - FigRig.puls(t, 0.55, 0.65, 0.85)
			p.ort.y = -(bein + rd * 0.5) + rd * 0.06 * s
			p.d[RUMPF] = v(-steil * 0.25 + 0.03 * FigRig.c(t), 0, 0.045 * FigRig.s(t * 2.0))
			p.d[KOPF] = v(steil * 0.25 + 0.1 * FigRig.puls(t, 0.86, 0.9, 0.98), 0.55 * blick)
			p.d[BEIN_L].x = 1.2 + 0.25 * s
			p.d[BEIN_R].x = 1.2 - 0.25 * s
			p.d[SCHWANZ] = v(-0.15, 0.5 * FigRig.s(t * 7.0) * FigRig.puls(t, 0.44, 0.48, 0.56))


# --- Mesh ---------------------------------------------------------------------------

static func netz(name: String) -> ArrayMesh:
	if _netze.has(name):
		return _netze[name]
	var a := art(name)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rl: float = a.rl
	var rd: float = a.rd
	var hb := _mitte(a)
	var kr: float = a.kopf
	var ruecken: Color = a.ruecken
	var bauch: Color = a.bauch
	var fluegel: Color = a.fluegel
	var kopf_f: Color = a.kopf_f if a.kopf_f != null else ruecken.lightened(0.04)
	var st3 := N.MASKE_STOFF
	# Rumpf, vorn leicht angehoben, mit Brust
	N.teil(st, N.ball(1.0, 7, 4), N.at(0, hb, 0, Vector3(-0.22, 0, 0), Vector3(rd * 0.92, rd * 0.88, rl * 0.5)), ruecken, RUMPF, st3)
	N.teil(st, N.ball(1.0, 6, 3), N.at(0, hb - rd * 0.12, rl * 0.1, Vector3(-0.22, 0, 0), Vector3(rd * 0.84, rd * 0.82, rl * 0.38)), bauch, RUMPF)
	# Hals und Kopf
	var km := Vector3(0, hb + float(a.hals) + rd * 0.35, rl * 0.36)
	var hals_fuss := Vector3(0, hb + rd * 0.2, rl * 0.26)
	var hals_l := (km - hals_fuss).length()
	var neig := atan2(km.z - hals_fuss.z, km.y - hals_fuss.y)
	N.teil(st, N.cyl(kr * 0.8, rd * 0.62, hals_l, 6), N.at(0, 0, 0, Vector3(neig, 0, 0)).translated((km + hals_fuss) * 0.5), kopf_f.darkened(0.06), KOPF, st3)
	N.teil(st, N.ball(1.0, 6, 3), N.at(km.x, km.y, km.z, Vector3.ZERO, Vector3(kr * 0.95, kr * 0.95, kr * 1.1)), kopf_f, KOPF, st3)
	var sl: float = a.schnabel
	if a.platt:
		# Breiter, flacher Schnabel mit runder Spitze.
		N.teil(st, N.box(kr * 0.85, kr * 0.34, sl), N.at(0, km.y - kr * 0.2, km.z + kr * 0.8 + sl * 0.5, Vector3(0.12, 0, 0)), a.schnabel_f, KOPF)
		N.teil(st, N.ball(1.0, 5, 2), N.at(0, km.y - kr * 0.26, km.z + kr * 0.8 + sl, Vector3.ZERO, Vector3(kr * 0.45, kr * 0.18, kr * 0.36)), (a.schnabel_f as Color).darkened(0.1), KOPF)
	else:
		N.teil(st, N.cyl(0.0, kr * 0.42, sl, 4), N.at(0, km.y - kr * 0.12, km.z + kr * 0.85 + sl * 0.5, Vector3(PI * 0.5, 0, 0)), a.schnabel_f, KOPF)
	if a.ring != null:
		N.teil(st, N.cyl(kr * 0.86, kr * 0.96, hals_l * 0.22, 6), N.at(0, 0, 0, Vector3(neig, 0, 0)).translated(km.lerp(hals_fuss, 0.42)), a.ring, KOPF)
	if a.haken:
		N.teil(st, N.box(kr * 0.3, kr * 0.5, kr * 0.3), N.at(0, km.y - kr * 0.4, km.z + kr * 0.8 + sl * 0.85, Vector3(0.5, 0, 0)), Color("#3a2e27"), KOPF)
	var kamm: float = a.kamm
	if kamm > 0.0:
		N.teil(st, N.box(kr * 0.3, kr * (0.5 + 0.7 * kamm), kr * 1.3), N.at(0, km.y + kr * (0.95 + 0.3 * kamm), km.z + kr * 0.1), KAMM, KOPF)
		N.teil(st, N.box(kr * 0.3, kr * (0.4 + 0.5 * kamm), kr * 0.4), N.at(0, km.y - kr * 0.95, km.z + kr * 0.75), KAMM, KOPF)
	var sch := _schulter(a)
	var halb: float = float(a.spann) * 0.5
	var tiefe: float = a.tiefe
	var dick: float = maxf(0.008, rd * 0.1)
	for side in [1.0, -1.0]:
		var s: float = side
		N.teil(st, N.ball(1.0, 5, 2), N.at(s * kr * 0.86, km.y + kr * 0.15, km.z + kr * 0.4, Vector3.ZERO, Vector3(kr * 0.12, kr * 0.2, kr * 0.2)), AUGE, KOPF)
		N.teil(st, N.box(kr * 0.05, kr * 0.1, kr * 0.1), N.at(s * kr * 0.96, km.y + kr * 0.22, km.z + kr * 0.47), Color("#f3ecdc"), KOPF)
		# Schenkel: Das Bein kommt aus dem Gefieder.
		N.teil(st, N.ball(1.0, 5, 2), N.at(s * rd * 0.42, float(a.bein) + rd * 0.08, -rd * 0.05, Vector3.ZERO, Vector3(rd * 0.3, rd * 0.42, rd * 0.36)), bauch.darkened(0.05), RUMPF)
		var innen := FL_L if s > 0.0 else FL_R
		var aussen := SP_L if s > 0.0 else SP_R
		N.teil(st, N.box(halb + rd * 0.3, dick, tiefe), N.at(s * (sch.x + halb * 0.5 - rd * 0.15), sch.y, sch.z - tiefe * 0.3), (a.innen as Color) if a.innen != null else fluegel.lightened(0.05), innen, st3)
		N.teil(st, N.box(halb, dick * 0.8, tiefe * 0.82), N.at(s * (sch.x + halb * 1.5), sch.y, sch.z - tiefe * 0.36, Vector3(0, -0.2 * s, 0)), fluegel.darkened(0.12), aussen, st3)
		if a.finger:
			# Gespreizte Handschwingen
			for i in 3:
				N.teil(st, N.box(halb * 0.34, dick * 0.7, tiefe * 0.2), N.at(s * (sch.x + halb * 2.08), sch.y, sch.z - tiefe * (0.05 + 0.3 * i), Vector3(0, (-0.1 - 0.28 * i) * s, 0)), fluegel.darkened(0.25), aussen)
		# Beine und Füße
		var bein: float = a.bein
		var bd: float = maxf(0.008, rd * 0.13)
		N.teil(st, N.box(bd, bein, bd), N.at(s * rd * 0.42, bein * 0.5, 0), a.bein_f, BEIN_L if s > 0.0 else BEIN_R)
		N.teil(st, N.box(bd * 2.6, bd * 0.7, rd * 0.75), N.at(s * rd * 0.42, bd * 0.35, rd * 0.2), a.bein_f, BEIN_L if s > 0.0 else BEIN_R)
	# Schwanz
	var sw: Vector2 = a.schwanz
	var sf: Color = a.schwanz_f if a.schwanz_f != null else fluegel.darkened(0.15)
	var auf: float = a.schwanz_w
	var fuss := Vector3(0, hb + rd * 0.1, -rl * 0.42)
	var richtung := Basis.from_euler(Vector3(auf, 0, 0)) * Vector3(0, 0, -1)
	N.teil(st, N.box(sw.y * 0.62, dick, sw.x), N.at(0, 0, 0, Vector3(auf, 0, 0)).translated(fuss + richtung * sw.x * 0.45), sf, SCHWANZ, st3)
	# Fächer: zwei äußere Federn, leicht gespreizt und etwas kürzer.
	for side in [1.0, -1.0]:
		var quer := Basis.from_euler(Vector3(auf, 0, 0)) * Vector3(float(side), 0, 0)
		N.teil(st, N.box(sw.y * 0.34, dick * 0.8, sw.x * 0.86), N.at(0, 0, 0, Vector3(auf, 0.22 * float(side), 0)).translated(fuss + richtung * sw.x * 0.4 + quer * sw.y * 0.38 + Vector3(0, -dick * 0.6, 0)), sf.darkened(0.08), SCHWANZ)
	if auf > 0.5:
		N.teil(st, N.box(sw.y * 0.5, dick, sw.x * 0.8), N.at(0, 0, 0, Vector3(auf + 0.5, 0, 0)).translated(fuss + richtung * sw.x * 0.5 + Vector3(0, -sw.x * 0.12, -sw.x * 0.2)), sf.lightened(0.08), SCHWANZ)
	st.generate_normals()
	var mesh := st.commit()
	var weit := maxf(float(a.spann) * 1.4 + rd, 0.4)
	mesh.custom_aabb = AABB(Vector3(-weit, -0.3, -weit), Vector3(weit * 2.0, weit * 2.0 + 0.5, weit * 2.0))
	_netze[name] = mesh
	return mesh
