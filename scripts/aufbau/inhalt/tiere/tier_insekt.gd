extends RefCounted
## Insekten der Tier-Bibliothek: Schmetterling, Weißling, Zitronenfalter, Bläuling, Biene, Hummel, Libelle, Marienkäfer,
## Pfauenauge, Admiral.
## Bewusst größer als in echt,
## damit man sie aus der Höhe der Aufbau-Kamera noch sieht.
## Ein Körperbau, ein Satz Tätigkeiten; jede Art ist eine Zeile Maße und Farben (ARTEN).
## Die Flügel sind flach ausgebreitet gebaut; Flügel z = Schlag (links +, rechts -).

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const N = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")

const NAMEN: Array = ["sitzen", "fliegen", "schweben"]
const SITZEN := 0
const FLIEGEN := 1
const SCHWEBEN := 2
## sitzen fest; fliegen und schweben = `schlag` der Art.
const TEMPO: Array = [2.4, 14.0, 14.0]
const RUHE: Array = [SITZEN]
const GANG := FLIEGEN
const FLUCHT := FLIEGEN
const WACH := SCHWEBEN
const LUFT := true

const RUMPF := 1
const FL_L := 2
const FL_R := 3
const HF_L := 4
const HF_R := 5

## lang = Körperlänge, dick = Körperradius, fluegel = Länge und Tiefe eines Flügels, hinter = zweites Paar
## (Länge, Tiefe; null = keins), paar = Hinterflügel schlagen eigenständig (Libelle), weite = Ausschlag,
## schlag = Flügelschläge (rad/s), flug = Tempo (m/s), flughoehe = von bis, rast = Sekunden am Ort (von bis),
## sitzt = Anteil der Rasten im Sitzen (sonst schwebend), wackel = seitliches Gaukeln (m).
const GRUND := {
	"lang": 0.08, "dick": 0.011, "fluegel": Vector2(0.1, 0.085), "hinter": Vector2(0.075, 0.075), "paar": false,
	"weite": 1.15, "schlag": 14.0, "flug": 0.9, "flughoehe": Vector2(0.4, 1.3), "rast": Vector2(2.0, 5.0),
	"sitzt": 0.8, "wackel": 0.25, "leib": Color("#3a2e27"), "fluegel_f": Color("#e08a3a"),
	"rand_f": Color("#3a2e27"), "streifen": null, "takt": 1.0, "scheu": 1.2, "zahm": false,
}

const ARTEN := {
	"schmetterling": {},
	"weissling": {"fluegel_f": Color("#f3ecdc"), "rand_f": Color("#8f8a80"), "flug": 1.0},
	"zitronenfalter": {"fluegel_f": Color("#e8d86a"), "rand_f": Color("#c9b84e"), "flug": 1.0},
	"blaeuling": {
		"lang": 0.06, "dick": 0.009, "fluegel": Vector2(0.075, 0.065), "hinter": Vector2(0.058, 0.058),
		"fluegel_f": Color("#8fa9d9"), "rand_f": Color("#5a6f9a"), "flug": 0.8, "wackel": 0.2,
	},
	"hummel": {
		"lang": 0.095, "dick": 0.034, "fluegel": Vector2(0.065, 0.036), "hinter": null, "weite": 0.7, "schlag": 46.0,
		"flug": 1.5, "flughoehe": Vector2(0.25, 0.7), "rast": Vector2(1.5, 3.5), "sitzt": 0.6, "wackel": 0.1,
		"leib": Color("#3a2e27"), "streifen": Color("#e2b23c"), "fluegel_f": Color("#e8eef0"),
		"rand_f": Color("#cfd8dc"), "scheu": 0.8,
	},
	"biene": {
		"lang": 0.07, "dick": 0.022, "fluegel": Vector2(0.055, 0.032), "hinter": null, "weite": 0.75, "schlag": 60.0,
		"flug": 2.2, "flughoehe": Vector2(0.3, 0.8), "rast": Vector2(1.0, 2.5), "sitzt": 0.5, "wackel": 0.06,
		"leib": Color("#e2b23c"), "streifen": Color("#3a2e27"), "fluegel_f": Color("#e8eef0"),
		"rand_f": Color("#cfd8dc"), "scheu": 0.8,
	},
	"libelle": {
		"lang": 0.2, "dick": 0.014, "fluegel": Vector2(0.13, 0.034), "hinter": Vector2(0.115, 0.036), "paar": true,
		"weite": 0.5, "schlag": 48.0, "flug": 3.5, "flughoehe": Vector2(0.6, 1.5), "rast": Vector2(1.0, 3.0),
		"sitzt": 0.15, "wackel": 0.03, "leib": Color("#4f9aa8"), "fluegel_f": Color("#e8eef0"),
		"rand_f": Color("#b9c9cf"), "scheu": 1.5,
	},
	# Runde 3
	"marienkaefer": {
		"lang": 0.05, "dick": 0.024, "fluegel": Vector2(0.042, 0.03), "hinter": null, "weite": 0.7, "schlag": 50.0,
		"flug": 1.2, "flughoehe": Vector2(0.2, 0.6), "rast": Vector2(3.0, 7.0), "sitzt": 0.9, "wackel": 0.08,
		"leib": Color("#c9483a"), "streifen": Color("#2f2520"), "fluegel_f": Color("#e8eef0"),
		"rand_f": Color("#cfd8dc"), "scheu": 0.8,
	},
	"pfauenauge": {"fluegel_f": Color("#a5482f"), "rand_f": Color("#5a6f9a"), "flug": 0.95},
	"admiral": {"fluegel_f": Color("#3a302c"), "rand_f": Color("#d9703a"), "flug": 1.1, "wackel": 0.2},
}

static var _arten := {}
static var _netze := {}


static func art(name: String) -> Dictionary:
	if _arten.has(name):
		return _arten[name]
	var a := GRUND.duplicate()
	a.merge(ARTEN[name], true)
	a["name"] = name
	a["falter"] = true
	_arten[name] = a
	return a


static func rig(name: String) -> Dictionary:
	var a := art(name)
	return FigRig.neu("tier_" + name, gelenke(a), NAMEN, pose.bind(a))


static func tempo(name: String, nr: int) -> float:
	if nr == SITZEN:
		return float(TEMPO[nr])
	return float(art(name).schlag)


## Weg je Flügelschlag, so gewählt, dass Tempo mal Weg die Geschwindigkeit der Art ergibt.
static func schritt(name: String, nr: int) -> float:
	if nr == FLIEGEN:
		return float(art(name).flug) * TAU / tempo(name, nr)
	return 0.0


static func hoehe(name: String) -> float:
	var a := art(name)
	return float(a.dick) * 2.3


static func laenge(name: String) -> float:
	var a := art(name)
	return maxf(float(a.lang), float((a.fluegel as Vector2).x) * 2.0)


static func v(x: float, y := 0.0, z := 0.0) -> Vector3:
	return Vector3(x, y, z)


static func gelenke(a: Dictionary) -> Array:
	var l: float = a.lang
	var d: float = a.dick
	return [
		["wurzel", -1, Vector3.ZERO],
		["rumpf", 0, Vector3(0, d, 0)],
		["fluegel_l", RUMPF, Vector3(d * 0.5, d * 1.6, l * 0.14)],
		["fluegel_r", RUMPF, Vector3(-d * 0.5, d * 1.6, l * 0.14)],
		["hinter_l", RUMPF, Vector3(d * 0.5, d * 1.6, l * 0.02)],
		["hinter_r", RUMPF, Vector3(-d * 0.5, d * 1.6, l * 0.02)],
	]


static func pose(nr: int, t: float, p: FigRig.Pose, a: Dictionary) -> void:
	var s := FigRig.s(t)
	var weite: float = a.weite
	match nr:
		SITZEN:
			# Flügel fast geschlossen über dem Rücken, öffnen sich langsam und klappen wieder zu.
			var offen := FigRig.puls(t, 0.15, 0.4, 0.85)
			var z := weite * (1.05 - 0.75 * offen) if not a.paar else 0.08 * offen
			p.d[FL_L].z = z
			p.d[FL_R].z = -z
			p.d[HF_L].z = z
			p.d[HF_R].z = -z
		FLIEGEN, SCHWEBEN:
			var hinten := FigRig.s(t + 0.5) if a.paar else s
			p.d[FL_L].z = weite * s + 0.15
			p.d[FL_R].z = -weite * s - 0.15
			p.d[HF_L].z = weite * hinten + 0.1
			p.d[HF_R].z = -weite * hinten - 0.1
			# Der Leib wippt gegen den Schlag; im Flug neigt er sich nach vorn.
			p.ort.y = -float(a.dick) * 0.8 * s * minf(1.0, weite)
			p.d[RUMPF].x = 0.25 if nr == FLIEGEN else -0.1


# --- Mesh ---------------------------------------------------------------------------

static func netz(name: String) -> ArrayMesh:
	if _netze.has(name):
		return _netze[name]
	var a := art(name)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var l: float = a.lang
	var d: float = a.dick
	var leib: Color = a.leib
	# Leib: Kopf, Brust, Hinterleib
	N.teil(st, N.ball(1.0, 5, 3), N.at(0, d, l * 0.14, Vector3.ZERO, Vector3(d * 1.1, d, l * 0.2)), leib, RUMPF)
	N.teil(st, N.ball(d * 0.85, 5, 2), N.at(0, d * 1.05, l * 0.4), leib.darkened(0.25), RUMPF)
	if a.streifen != null:
		for i in 3:
			var z := -l * (0.02 + 0.15 * i)
			var gr := 1.15 - 0.15 * i
			N.teil(st, N.cyl(d * gr, d * gr, l * 0.15, 6), N.at(0, d, z, Vector3(PI * 0.5, 0, 0)), leib if i % 2 == 1 else (a.streifen as Color), RUMPF)
	else:
		N.teil(st, N.box(d * 1.1, d * 1.1, l * 0.62), N.at(0, d * 0.95, -l * 0.2), leib.darkened(0.12), RUMPF)
	var fl: Vector2 = a.fluegel
	var farbe: Color = a.fluegel_f
	var rand: Color = a.rand_f
	var duenn: float = maxf(0.002, d * 0.14)
	for side in [1.0, -1.0]:
		var s: float = side
		var vorn := FL_L if s > 0.0 else FL_R
		var hinten := HF_L if s > 0.0 else HF_R
		if not a.paar:
			hinten = vorn
		var fy := d * 1.6
		# Flügel als flache, kantige Scheiben; außen ein dunklerer Rand.
		N.teil(st, N.ball(1.0, 6, 2), N.at(s * (d * 0.5 + fl.x * 0.5), fy, l * 0.14 + fl.y * 0.22, Vector3(0, 0.3 * s, 0), Vector3(fl.x * 0.52, duenn, fl.y * 0.5)), farbe, vorn, N.MASKE_STOFF)
		N.teil(st, N.ball(1.0, 5, 2), N.at(s * (d * 0.5 + fl.x * 0.84), fy + duenn * 0.4, l * 0.14 + fl.y * 0.34, Vector3(0, 0.3 * s, 0), Vector3(fl.x * 0.2, duenn, fl.y * 0.3)), rand, vorn)
		if a.hinter != null:
			var hf: Vector2 = a.hinter
			N.teil(st, N.ball(1.0, 6, 2), N.at(s * (d * 0.5 + hf.x * 0.48), fy - duenn, l * 0.02 - hf.y * 0.4, Vector3(0, -0.35 * s, 0), Vector3(hf.x * 0.5, duenn, hf.y * 0.5)), farbe.darkened(0.1), hinten, N.MASKE_STOFF)
			N.teil(st, N.ball(1.0, 5, 2), N.at(s * (d * 0.5 + hf.x * 0.8), fy - duenn * 0.6, l * 0.02 - hf.y * 0.55, Vector3(0, -0.35 * s, 0), Vector3(hf.x * 0.17, duenn, hf.y * 0.26)), rand, hinten)
	st.generate_normals()
	var mesh := st.commit()
	var weit := maxf(fl.x * 3.0, 0.15)
	mesh.custom_aabb = AABB(Vector3(-weit, -0.15, -weit), Vector3(weit * 2.0, weit * 2.0 + 0.3, weit * 2.0))
	_netze[name] = mesh
	return mesh
