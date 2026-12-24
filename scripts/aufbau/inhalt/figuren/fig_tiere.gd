extends RefCounted
## Tiere der Heide: Gerüste und Tätigkeiten für Schaf und Vogel (gleicher Shader wie die Insulaner).
## Vorzeichen wie in fig_posen.gd: Bein x < 0 = nach vorn, Hals/Kopf x > 0 = senken, y > 0 = nach links.

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")

# --- Schaf --------------------------------------------------------------------------

const SCHAF_NAMEN: Array = ["stehen", "gehen", "grasen", "kauen", "liegen", "huepfen", "rennen"]
const S_STEHEN := 0
const S_GEHEN := 1
const S_GRASEN := 2
const S_KAUEN := 3
const S_LIEGEN := 4
const S_HUEPFEN := 5
const S_RENNEN := 6
## Empfohlener Takt (Bogenmaß je Sekunde) und Weg je Durchlauf bei Größe 1.
const SCHAF_TEMPO: Array = [1.4, 6.4, 1.5, 1.8, 1.1, 8.5, 11.0]
const SCHAF_SCHRITT := {S_GEHEN: 0.76, S_HUEPFEN: 0.7, S_RENNEN: 1.5}

const S_RUMPF := 1
const S_HALS := 2
const S_KOPF := 3
const S_VL := 4
const S_VR := 5
const S_HL := 6
const S_HR := 7
const S_SCHWANZ := 8
const S_BEIN := 0.44

const SCHAF_GELENKE: Array = [
	["wurzel", -1, Vector3(0, 0, 0)],
	["rumpf", 0, Vector3(0, 0.6, 0)],
	["hals", 1, Vector3(0, 0.7, 0.3)],
	["kopf", 2, Vector3(0, 0.9, 0.5)],
	["bein_vl", 0, Vector3(0.17, 0.44, 0.28)],
	["bein_vr", 0, Vector3(-0.17, 0.44, 0.28)],
	["bein_hl", 0, Vector3(0.17, 0.44, -0.3)],
	["bein_hr", 0, Vector3(-0.17, 0.44, -0.3)],
	["schwanz", 1, Vector3(0, 0.68, -0.44)],
]


static func schaf() -> Dictionary:
	return FigRig.neu("schaf", SCHAF_GELENKE, SCHAF_NAMEN, schaf_pose)


static func v(x: float, y := 0.0, z := 0.0) -> Vector3:
	return Vector3(x, y, z)


static func schaf_pose(nr: int, t: float, p: FigRig.Pose) -> void:
	var a := FigRig.s(t)
	var k := FigRig.c(t)
	var wedel := FigRig.s(t * 6.0) * FigRig.puls(t, 0.55, 0.7, 0.95)
	match nr:
		S_STEHEN:
			p.d[S_HALS] = v(0.04 * a, 0.2 * FigRig.puls(t, 0.1, 0.3, 0.5))
			p.d[S_SCHWANZ].y = 0.7 * wedel
			p.d[S_KOPF].z = 0.12 * FigRig.puls(t, 0.6, 0.66, 0.74)
		S_GEHEN:
			var w := 0.42
			p.d[S_VL].x = -w * a
			p.d[S_HR].x = -w * a
			p.d[S_VR].x = w * a
			p.d[S_HL].x = w * a
			p.ort.y = -S_BEIN * (1.0 - cos(w * a))
			p.d[S_RUMPF] = v(0.015 * FigRig.c(t * 2.0), 0, 0.03 * k)
			p.d[S_HALS].x = 0.1 + 0.07 * FigRig.c(t * 2.0)
			p.d[S_SCHWANZ].y = 0.25 * a
		S_GRASEN:
			# Kopf am Boden, rupft in kurzen Zügen und wandert dabei langsam von Seite zu Seite.
			var rupf := FigRig.s(t * 5.0)
			p.d[S_RUMPF].x = 0.07
			p.d[S_HALS] = v(1.72 + 0.07 * rupf, 0.3 * a)
			p.d[S_KOPF] = v(-0.62 + 0.14 * rupf)
			p.d[S_VL].x = -0.16
			p.d[S_VR].x = 0.08
			p.d[S_SCHWANZ].y = 0.6 * wedel
			p.ort.y = -0.008
		S_KAUEN:
			# Kopf oben, mahlt seitlich und schaut sich um.
			var blick := FigRig.puls(t, 0.1, 0.3, 0.5) - FigRig.puls(t, 0.55, 0.72, 0.95)
			p.d[S_HALS] = v(-0.12, 0.55 * blick)
			p.d[S_KOPF] = v(0.03 * FigRig.s(t * 7.0), 0, 0.13 * FigRig.s(t * 7.0))
			p.d[S_SCHWANZ].y = 0.5 * wedel
		S_LIEGEN:
			p.ort.y = -0.33
			p.d[S_VL] = v(-1.45, 0, 0.03)
			p.d[S_VR] = v(-1.45, 0, -0.03)
			p.d[S_HL] = v(-1.5, 0, 0.08)
			p.d[S_HR] = v(-1.5, 0, -0.08)
			p.d[S_RUMPF] = v(0.012 * a, 0, 0.05)
			p.d[S_HALS] = v(0.12 + 0.03 * a, 0.3 * FigRig.puls(t, 0.2, 0.4, 0.7))
			p.d[S_KOPF].z = 0.1 * FigRig.s(t * 6.0)
		S_HUEPFEN:
			# Bocksprung des Lamms: alle vier ab, im Flug angezogen.
			var hoch := maxf(0.0, a)
			p.ort.y = 0.34 * hoch - 0.03 * maxf(0.0, -a)
			p.d[S_RUMPF].x = -0.22 * k * (0.4 + hoch)
			p.d[S_VL].x = -0.75 * hoch + 0.12
			p.d[S_VR].x = -0.6 * hoch + 0.12
			p.d[S_HL].x = 0.7 * hoch - 0.1
			p.d[S_HR].x = 0.85 * hoch - 0.1
			p.d[S_HALS].x = -0.2 * hoch
			p.d[S_SCHWANZ] = v(-0.8 * hoch, 0.4 * FigRig.s(t * 4.0))
		S_RENNEN:
			var vorn := FigRig.s(t)
			var hinten := FigRig.s(t + 0.28)
			p.d[S_VL].x = -0.75 * vorn
			p.d[S_VR].x = -0.75 * FigRig.s(t + 0.08)
			p.d[S_HL].x = -0.75 * hinten
			p.d[S_HR].x = -0.75 * FigRig.s(t + 0.36)
			p.d[S_RUMPF].x = 0.12 * FigRig.c(t + 0.1)
			p.ort.y = 0.09 * maxf(0.0, FigRig.s(t + 0.6)) - 0.05
			p.d[S_HALS].x = 0.25 + 0.1 * k
			p.d[S_SCHWANZ].x = -0.5


# --- Vogel --------------------------------------------------------------------------

const VOGEL_NAMEN: Array = ["sitzen", "picken", "huepfen", "fliegen", "gleiten"]
const V_SITZEN := 0
const V_PICKEN := 1
const V_HUEPFEN := 2
const V_FLIEGEN := 3
const V_GLEITEN := 4
const VOGEL_TEMPO: Array = [2.2, 5.0, 9.0, 30.0, 3.0]

const V_RUMPF := 1
const V_KOPF := 2
const V_FL_L := 3
const V_FL_R := 4
const V_SCHWANZ := 5
const V_SP_L := 6
const V_SP_R := 7
const V_BEINE := 8

const VOGEL_GELENKE: Array = [
	["wurzel", -1, Vector3(0, 0, 0)],
	["rumpf", 0, Vector3(0, 0.1, 0)],
	["kopf", 1, Vector3(0, 0.13, 0.06)],
	["fluegel_l", 1, Vector3(0.035, 0.125, 0)],
	["fluegel_r", 1, Vector3(-0.035, 0.125, 0)],
	["schwanz", 1, Vector3(0, 0.1, -0.08)],
	["spitze_l", 3, Vector3(0.175, 0.125, 0)],
	["spitze_r", 4, Vector3(-0.175, 0.125, 0)],
	["beine", 1, Vector3(0, 0.07, 0)],
]


static func vogel() -> Dictionary:
	return FigRig.neu("vogel", VOGEL_GELENKE, VOGEL_NAMEN, vogel_pose)


## Flügel anlegen (auf = 0) bis halb geöffnet (auf = 1).
static func _anlegen(p: FigRig.Pose, auf := 0.0) -> void:
	# Angelegt liegen die Flügel wie ein kleines Dach schräg über dem Rücken.
	var z := lerpf(1.42, 0.5, auf)
	var dach := lerpf(0.95, 0.0, auf)
	p.d[V_FL_L] = v(dach, z, lerpf(-0.1, 0.25, auf))
	p.d[V_FL_R] = v(dach, -z, lerpf(0.1, -0.25, auf))
	p.d[V_SP_L] = v(0, lerpf(0.12, 0.1, auf), 0)
	p.d[V_SP_R] = v(0, lerpf(-0.12, -0.1, auf), 0)


static func vogel_pose(nr: int, t: float, p: FigRig.Pose) -> void:
	var a := FigRig.s(t)
	match nr:
		V_SITZEN:
			_anlegen(p)
			# Der Kopf ruckt von Blick zu Blick, wie bei kleinen Vögeln.
			var ruck := smoothstep(0.08, 0.16, t) - 2.0 * smoothstep(0.38, 0.52, t) + smoothstep(0.78, 0.86, t)
			p.d[V_KOPF] = v(0.25 * FigRig.puls(t, 0.6, 0.64, 0.74), 0.9 * ruck)
			p.d[V_SCHWANZ].x = -0.5 * FigRig.puls(t, 0.2, 0.24, 0.34)
		V_PICKEN:
			_anlegen(p)
			var pick := FigRig.puls(t, 0.08, 0.16, 0.26) + FigRig.puls(t, 0.3, 0.38, 0.48) + FigRig.puls(t, 0.52, 0.6, 0.72)
			p.d[V_RUMPF].x = 0.85 * pick
			p.d[V_BEINE].x = -0.85 * pick
			p.d[V_KOPF] = v(0.35 * pick, 0.7 * FigRig.puls(t, 0.76, 0.82, 0.96))
			p.d[V_SCHWANZ].x = -0.3 * pick
		V_HUEPFEN:
			var hoch := maxf(0.0, a)
			_anlegen(p, 0.5 * hoch)
			p.ort.y = 0.07 * hoch
			p.d[V_RUMPF].x = 0.2 * FigRig.c(t)
			p.d[V_BEINE].x = 0.5 * hoch - 0.2 * FigRig.c(t)
		V_FLIEGEN:
			var spitze := FigRig.s(t - 0.16)
			p.d[V_RUMPF].x = 0.22
			p.d[V_FL_L].z = 0.95 * a + 0.1
			p.d[V_FL_R].z = -0.95 * a - 0.1
			p.d[V_SP_L].z = 0.6 * spitze
			p.d[V_SP_R].z = -0.6 * spitze
			p.d[V_BEINE].x = 1.35
			p.d[V_SCHWANZ].x = 0.15 * a
			p.ort.y = -0.03 * a
		V_GLEITEN:
			p.d[V_RUMPF].x = 0.25
			p.d[W_ROLL].z = 0.14 * a
			p.d[V_FL_L].z = 0.2 + 0.05 * FigRig.s(t * 2.0)
			p.d[V_FL_R].z = -0.2 - 0.05 * FigRig.s(t * 2.0)
			p.d[V_SP_L].z = 0.12
			p.d[V_SP_R].z = -0.12
			p.d[V_BEINE].x = 1.35
			p.d[V_SCHWANZ] = v(-0.05, 0.15 * a)


const W_ROLL := 0
