extends RefCounted
## Tätigkeiten der Insulaner und Wächter als Posen-Funktionen. Aus ihnen backt fig_rig.gd die Posen-Textur.
##
## Die Nummern 0 bis 11 sind mit dem Aufbau abgestimmt und bleiben fest; neue kommen hinten an.
## Vorzeichen (Figur blickt nach +Z, ihre rechte Hand liegt bei -X):
##   Schulter/Hüfte x < 0 = nach vorn, Ellbogen x < 0 = beugen, Knie x > 0 = beugen,
##   Rumpf/Kopf x > 0 = vorbeugen/nicken, y > 0 = nach links drehen,
##   Arm abspreizen: rechts z < 0, links z > 0.

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")

const NAMEN: Array = [
	"warten", "gehen", "axt", "tragen", "hacke", "spaten", "sichel", "schere", "hammer",
	"wache", "marsch", "ueben",
	"saeen", "jubeln", "umsehen", "strecken", "stirn", "sitzen", "laufen",
	"waffe_tragen", "angriff", "block", "winken",
]

const WARTEN := 0
const GEHEN := 1
const AXT := 2
const TRAGEN := 3
const HACKE := 4
const SPATEN := 5
const SICHEL := 6
const SCHERE := 7
const HAMMER := 8
const WACHE := 9
const MARSCH := 10
const UEBEN := 11
const SAEEN := 12
const JUBELN := 13
const UMSEHEN := 14
const STRECKEN := 15
const STIRN := 16
const SITZEN := 17
const LAUFEN := 18
const WAFFE_TRAGEN := 19
const ANGRIFF := 20
const BLOCK := 21
const WINKEN := 22

## Empfohlener Takt in Bogenmaß je Sekunde (INSTANCE_CUSTOM.x += TEMPO * delta). Gehen und Laufen besser nach
## dem Weg takten: x += Strecke / SCHRITT[...] * TAU, dann rutschen die Füße nicht.
const TEMPO: Array = [
	1.6, 8.6, 3.3, 6.0, 2.85, 2.17, 3.7, 1.96, 3.93,
	1.2, 7.4, 4.4,
	4.2, 7.0, 1.3, 1.5, 1.7, 1.0, 12.0,
	7.6, 5.0, 2.4, 6.0,
]
## Weg je Durchlauf (zwei Schritte) bei Figurgröße 1.
const SCHRITT := {GEHEN: 1.26, TRAGEN: 0.74, MARSCH: 1.2, SAEEN: 0.86, LAUFEN: 2.1, WAFFE_TRAGEN: 1.2}
## Was in einem Durchlauf geschieht: je Tätigkeit [Phase 0..1, Name]. Die Phase ist INSTANCE_CUSTOM.x / TAU.
## Genau dort kommt das Werkzeug auf (oder der Fuß, der Wurf, das Bündel): der Augenblick für Ton, Späne, Staub
## und das Zucken des Rohstoffs. Jede Phase liegt auf einer Stützstelle (n/64), die Bewegung knickt dort hart.
const EREIGNISSE := {
	AXT: [[0.5625, "schlag"]],
	HACKE: [[0.53125, "schlag"], [0.59375, "nachschlag"]],
	SPATEN: [[0.171875, "stich"], [0.375, "tritt"], [0.78125, "wurf"]],
	SICHEL: [[0.40625, "schnitt"], [0.71875, "ablegen"]],
	SCHERE: [
		[0.0625, "schnitt"], [0.125, "schnitt"], [0.1875, "schnitt"], [0.3125, "schnitt"], [0.375, "schnitt"],
		[0.4375, "schnitt"], [0.5625, "schnitt"], [0.625, "schnitt"], [0.6875, "schnitt"], [0.84375, "vlies"],
	],
	HAMMER: [[0.25, "schlag"], [0.59375, "schlag"]],
	TRAGEN: [[0.0, "tritt"], [0.5, "tritt"]],
}
## Die Phase des Aufpralls, auf die es ankommt (der erste Eintrag aus EREIGNISSE).
const AUFPRALL := {AXT: 0.5625, HACKE: 0.53125, SPATEN: 0.171875, SICHEL: 0.40625, SCHERE: 0.0625, HAMMER: 0.25}
## Arbeitspunkt jedes Werkzeugs im Raum der rechten Hand (Schneide, Spitze, Bahn): mit FigRig.gelenk_xf(...) * Punkt
## liegt er im Raum der Figur.
const WZ_SPITZE := {
	AXT: Vector3(-0.29, 0.34, 0.46), HACKE: Vector3(-0.29, 0.25, 0.6), SPATEN: Vector3(-0.29, 0.56, 0.89),
	SICHEL: Vector3(-0.29, 0.36, 0.3), SCHERE: Vector3(-0.29, 0.56, 0.28), HAMMER: Vector3(-0.29, 0.45, 0.34),
}

## Wo das Werkzeug im Aufprall liegt, im Raum der Figur (+Z vorn, +X links, Meter): Dorthin gehört der Rohstoff.
##   AXT: Kerbe an der Vorderseite des Stamms. HACKE: Oberseite des Felsbrockens. SPATEN: Einstich im Boden.
##   SICHEL: Halme, eine Handbreit über dem Boden. SCHERE: Flanke des Schafs, das quer vor der Figur steht
##   (seine Mitte liegt 0,34 dahinter). HAMMER: Kopf des Pfostens oder Nagels.
const TREFFER := {
	AXT: Vector3(0.04, 0.47, 0.82), HACKE: Vector3(0.06, 0.24, 0.92), SPATEN: Vector3(0.0, 0.0, 0.5),
	SICHEL: Vector3(0.15, 0.34, 0.6), SCHERE: Vector3(0.05, 0.6, 0.5), HAMMER: Vector3(-0.05, 0.88, 0.5),
}

## Ruhe-Varianten, zwischen denen eine wartende Figur wechseln kann.
const RUHE: Array = [WARTEN, UMSEHEN, STRECKEN, STIRN, WARTEN, UMSEHEN]

# Werkzeuge (UV2.x der Ecken)
const WZ_AXT := 1
const WZ_HACKE := 2
const WZ_SPATEN := 3
const WZ_SICHEL := 4
const WZ_SCHERE := 5
const WZ_HAMMER := 6
const WZ_SAAT := 7
const WZ_KIEPE := 8

# Gelenke
const W := 0
const R := 1
const K := 2
const OL := 3
const UL := 4
const OR := 5
const UR := 6
const BL := 7
const SL := 8
const BR := 9
const SR := 10
const HR := 11
const HL := 12
const LA := 13
const FL := 14
const FR := 15

## Stützstellen je Durchlauf (mehr als bei den Tieren, damit ein Schlag hart aufkommt).
const PROBEN := 64

const BEIN := 0.56
const HUEFTE := 0.56
const SCHULTER := 0.29

const GELENKE: Array = [
	["wurzel", -1, Vector3(0, 0, 0)],
	["rumpf", 0, Vector3(0, 0.56, 0)],
	["kopf", 1, Vector3(0, 1.12, 0)],
	["oberarm_l", 1, Vector3(0.29, 1.02, 0)],
	["unterarm_l", 3, Vector3(0.29, 0.78, 0)],
	["oberarm_r", 1, Vector3(-0.29, 1.02, 0)],
	["unterarm_r", 5, Vector3(-0.29, 0.78, 0)],
	["bein_l", 0, Vector3(0.11, 0.56, 0)],
	["schienbein_l", 7, Vector3(0.11, 0.3, 0)],
	["bein_r", 0, Vector3(-0.11, 0.56, 0)],
	["schienbein_r", 9, Vector3(-0.11, 0.3, 0)],
	["hand_r", 6, Vector3(-0.29, 0.56, 0)],
	["hand_l", 4, Vector3(0.29, 0.56, 0)],
	["last", 1, Vector3(0, 1.0, -0.3)],
	["fuss_l", 8, Vector3(0.11, 0.08, 0)],
	["fuss_r", 10, Vector3(-0.11, 0.08, 0)],
]


static func rig() -> Dictionary:
	return FigRig.neu("mensch", GELENKE, NAMEN, pose, PROBEN)


## Ereignisse (Namen aus EREIGNISSE), die fällig wurden, während der Takt von takt_alt auf takt_neu stieg.
## Beide im Bogenmaß und fortlaufend, also vor dem Begrenzen auf 0..TAU:
##   var neu := takt + P.TEMPO[nr] * delta
##   for name in P.ereignisse(nr, takt, neu): …   # "schlag": Späne, Ton, der Baum zuckt
##   takt = fposmod(neu, TAU)
static func ereignisse(nr: int, takt_alt: float, takt_neu: float) -> Array:
	var aus: Array = []
	for e in EREIGNISSE.get(nr, []):
		var faellig := float(e[0]) * TAU
		faellig += ceilf((takt_alt - faellig) / TAU) * TAU
		if faellig <= takt_alt:
			faellig += TAU
		if faellig <= takt_neu:
			aus.append(e[1])
	return aus


static func v(x: float, y := 0.0, z := 0.0) -> Vector3:
	return Vector3(x, y, z)


## Schrittfolge: Beine, Knie und der Höhenausgleich, damit das Standbein den Boden hält.
static func _schritt(t: float, p: FigRig.Pose, weite: float, knie := 0.8) -> void:
	var a := FigRig.s(t)
	var k := FigRig.c(t)
	p.d[BL].x = -weite * a
	p.d[BR].x = weite * a
	p.d[SL].x = knie * maxf(0.0, k) + 0.08
	p.d[SR].x = knie * maxf(0.0, -k) + 0.08
	p.ort.y = -BEIN * (1.0 - cos(weite * a)) - 0.004


## Richtet Werkzeug oder Speer in der rechten Hand aus: summe ist der Winkel des Stiels zur Blickrichtung
## (0 = waagrecht nach vorn, -PI/2 = senkrecht nach oben, > 0 = nach unten), gleich wie der Arm gerade steht.
static func _halt(p: FigRig.Pose, summe: float) -> void:
	p.d[HR].x = summe - (p.d[R].x + p.d[OR].x + p.d[UR].x)


static func _atmen(t: float, p: FigRig.Pose, staerke := 1.0) -> void:
	var a := FigRig.s(t)
	p.d[R].x += 0.018 * a * staerke
	p.d[OL].z += 0.07 + 0.02 * a * staerke
	p.d[OR].z -= 0.07 + 0.02 * a * staerke
	p.d[UL].x -= 0.12
	p.d[UR].x -= 0.12


## Sohlenpunkte (Ferse, Spitze) in der Ruhepose, je Seite gespiegelt.
const SOHLE: Array = [Vector3(0.11, 0, -0.095), Vector3(0.11, 0, 0.175)]
## Tätigkeiten mit Flugphase: hier wird die Figur nur angehoben, nie auf den Boden gezogen.
const SPRUNG: Array = [JUBELN, LAUFEN]
## Tätigkeiten, die fig_arbeit.gd aus Werkzeugbahn und Standfüßen rechnet.
const ARBEIT: Array = [AXT, TRAGEN, HACKE, SPATEN, SICHEL, SCHERE, HAMMER]

static var _arbeit: GDScript = null


static func pose(nr: int, t: float, p: FigRig.Pose) -> void:
	if nr in ARBEIT:
		# Abbau und Arbeit: Werkzeugbahn und feste Füße, vorab durchgerechnet (fig_arbeit.gd).
		if _arbeit == null:
			_arbeit = load("res://scripts/aufbau/inhalt/figuren/fig_arbeit.gd")
		_arbeit.pose(nr, t, p)
		return
	_roh(nr, t, p)
	if nr == SITZEN:
		return
	erde(p, nr not in SPRUNG)


## Erden: Der tiefste Punkt beider Sohlen liegt genau auf dem Boden, wie auch immer die Beine stehen.
## senken = false: nur aus dem Boden holen, nie hinunterziehen (Flugphase).
static func erde(p: FigRig.Pose, senken := true) -> void:
	var rig := {"gelenke": GELENKE}
	var tief := INF
	for seite in [[FL, 1.0], [FR, -1.0]]:
		var xf := FigRig._kette(rig, p, seite[0])
		for punkt in SOHLE:
			tief = minf(tief, (xf * Vector3(punkt.x * seite[1], punkt.y, punkt.z)).y)
	if tief < 0.0 or senken:
		p.ort.y -= tief


static func _roh(nr: int, t: float, p: FigRig.Pose) -> void:
	var a := FigRig.s(t)
	var k := FigRig.c(t)
	match nr:
		WARTEN:
			_atmen(t, p)
			p.d[W].z = 0.02 * a
			p.d[K].y = 0.1 * FigRig.s(t + 0.2)
			p.d[BL].z = 0.04
			p.d[BR].z = -0.04
		GEHEN:
			_schritt(t, p, 0.6)
			p.d[OL].x = 0.5 * a
			p.d[OR].x = -0.5 * a
			p.d[UL].x = -0.3 + 0.15 * a
			p.d[UR].x = -0.3 - 0.15 * a
			p.d[R].x = 0.06
			p.d[R].y = 0.09 * a
			p.d[K].y = -0.06 * a
			p.d[W].z = 0.025 * k
		LAUFEN:
			_schritt(t, p, 0.95, 1.5)
			p.ort.y += 0.07 * absf(k)
			p.d[OL] = v(0.9 * a, 0, 0.12)
			p.d[OR] = v(-0.9 * a, 0, -0.12)
			p.d[UL].x = -1.3
			p.d[UR].x = -1.3
			p.d[R] = v(0.26, 0.16 * a)
			p.d[K] = v(-0.2, -0.1 * a)
		AXT:
			# Seitlicher Hieb gegen den Stamm: Rumpf dreht aus, beide Hände führen den Stiel.
			var h := FigRig.hieb(t, 0.48, 0.62)
			p.wz = WZ_AXT
			FigRig.misch(p, {
				R: v(0.14, 0.42), K: v(0.05, -0.3),
				OR: v(-1.15, 0.5, -0.1), UR: v(-0.35), HR: v(0.1, -1.25, 0.0),
				OL: v(-1.2, -0.55, -0.1), UL: v(-0.75),
			}, {
				R: v(0.02, -0.72), K: v(-0.05, 0.55),
				OR: v(-1.35, -0.35, -0.5), UR: v(-0.9), HR: v(0.5, -1.0, 0.0),
				OL: v(-1.3, -0.75, -0.2), UL: v(-1.2),
			}, h)
			p.d[BL] = v(-0.22, 0, 0.16)
			p.d[BR] = v(0.2, 0, -0.16)
			p.d[SL].x = 0.25
			p.d[SR].x = 0.12
			p.ort.y = -0.035
		HACKE:
			# Über den Kopf und mit Schwung hinab: Stein klopfen.
			var h2 := FigRig.hieb(t, 0.5, 0.63)
			p.wz = WZ_HACKE
			FigRig.misch(p, {
				R: v(0.4), K: v(-0.15),
				OR: v(-0.95, 0.25, 0), UR: v(-0.2),
				OL: v(-0.95, -0.42, 0), UL: v(-0.3),
				BL: v(-0.5), SL: v(0.62), BR: v(0.22), SR: v(0.5),
			}, {
				R: v(-0.2), K: v(0.1),
				OR: v(-2.65, 0.2, 0), UR: v(-0.75),
				OL: v(-2.6, -0.35, 0), UL: v(-0.8),
				BL: v(-0.3), SL: v(0.34), BR: v(0.16), SR: v(0.2),
			}, h2)
			_halt(p, lerpf(0.55, -2.25, h2))
			p.ort.y = lerpf(-0.1, -0.03, h2)
		SPATEN:
			# Einstechen, mit dem Fuß nachtreten, anheben und zur Seite werfen.
			var stich := FigRig.puls(t, 0.0, 0.2, 0.5)
			var tritt := FigRig.puls(t, 0.14, 0.3, 0.46)
			var wurf := FigRig.puls(t, 0.5, 0.72, 0.98)
			p.wz = WZ_SPATEN
			p.d[R] = v(0.3 + 0.28 * stich - 0.2 * wurf, -0.75 * wurf)
			p.d[K] = v(0.1 - 0.1 * wurf, 0.4 * wurf)
			p.d[OR] = v(-0.55 - 0.15 * stich - 0.75 * wurf, 0.35, -0.1)
			p.d[UR] = v(-0.5 - 0.5 * wurf)
			p.d[OL] = v(-0.9 - 0.2 * stich - 0.5 * wurf, -0.5, 0)
			p.d[UL] = v(-0.5 - 0.3 * wurf)
			p.d[BL] = v(-0.3 - 0.55 * tritt, 0, 0.1)
			p.d[SL] = v(0.3 + 0.8 * tritt)
			p.d[BR] = v(0.25, 0, -0.1)
			p.d[SR] = v(0.25)
			p.d[HR].y = 0.1
			_halt(p, 1.15 + 0.1 * stich - 1.0 * wurf)
			p.ort.y = -0.05
		SICHEL:
			# Tief gebückt, die Linke greift die Halme, die Rechte zieht die Sichel durch.
			var zug := FigRig.hieb(t, 0.45, 0.66)
			p.wz = WZ_SICHEL
			p.d[R] = v(0.95 + 0.06 * a, -0.25 + 0.5 * zug)
			p.d[K] = v(-0.45, 0.1)
			p.d[OR] = v(-0.9, 0.2 - 0.9 * zug, -0.35 - 0.5 * zug)
			p.d[UR] = v(-0.55 - 0.3 * zug)
			p.d[HR] = v(0, 0.6 - 1.4 * zug, 0)
			p.d[OL] = v(-1.25, -0.3, 0.1)
			p.d[UL] = v(-0.5 - 0.25 * FigRig.puls(t, 0.5, 0.66, 0.9))
			p.d[BL] = v(-0.75, 0, 0.12)
			p.d[SL] = v(0.95)
			p.d[BR] = v(-0.25, 0, -0.12)
			p.d[SR] = v(0.85)
			p.ort.y = -0.13
		SCHERE:
			# Kniend am Schaf: die Linke hält, die Rechte schneidet in kurzen Zügen.
			var schnitt := FigRig.s(t * 3.0)
			var wander := FigRig.s(t)
			p.wz = WZ_SCHERE
			p.d[R] = v(0.5, 0.12 * wander)
			p.d[K] = v(0.2, -0.1 * wander)
			p.d[OR] = v(-1.0 + 0.1 * wander, 0.3 + 0.2 * wander, -0.1)
			p.d[UR] = v(-0.7 + 0.14 * schnitt)
			p.d[HR] = v(-0.5 + 0.25 * schnitt, 0.3, 0)
			p.d[OL] = v(-1.15, -0.35, 0.15)
			p.d[UL] = v(-0.35)
			p.d[BL] = v(-1.45)
			p.d[SL] = v(1.5)
			p.d[BR] = v(0.1)
			p.d[SR] = v(1.6)
			p.ort.y = -0.25
		HAMMER:
			# Kurze, feste Schläge aus Ellbogen und Schulter; die Linke hält gegen.
			var h3 := FigRig.hieb(t, 0.45, 0.6)
			p.wz = WZ_HAMMER
			p.d[R] = v(0.28 - 0.1 * h3, 0.1)
			p.d[K] = v(0.2 - 0.12 * h3)
			p.d[OR] = v(-0.75 - 0.7 * h3, 0.15, -0.1)
			p.d[UR] = v(-0.6 - 0.95 * h3)
			_halt(p, lerpf(0.3, -1.5, h3))
			p.d[OL] = v(-0.95, -0.3, 0)
			p.d[UL] = v(-0.6)
			p.d[BL] = v(-0.3, 0, 0.08)
			p.d[SL] = v(0.35)
			p.d[BR] = v(0.15, 0, -0.08)
			p.d[SR] = v(0.25)
			p.ort.y = -0.045
		TRAGEN:
			# Kiepe auf dem Rücken, die Hände an den Gurten, kurzer schwerer Schritt.
			_schritt(t, p, 0.46, 0.6)
			p.wz = WZ_KIEPE
			p.d[R] = v(0.2 + 0.02 * FigRig.c(t * 2.0), 0.05 * a)
			p.d[K] = v(-0.12)
			p.d[OL] = v(-0.55, -0.25, 0.05)
			p.d[OR] = v(-0.55, 0.25, -0.05)
			p.d[UL] = v(-2.0)
			p.d[UR] = v(-2.0)
			p.d[W].z = 0.03 * k
			p.d[LA] = v(0.02 * FigRig.c(t * 2.0), 0, -0.03 * k)
		SAEEN:
			# Langsamer Schritt, die Rechte greift in den Beutel und wirft im Bogen aus.
			_schritt(t, p, 0.4, 0.55)
			var wurf2 := FigRig.puls(t, 0.3, 0.55, 0.85)
			var griff := 1.0 - smoothstep(0.0, 0.2, t) + smoothstep(0.86, 1.0, t)
			p.wz = WZ_SAAT
			p.d[R] = v(0.06, 0.3 * wurf2 - 0.2 * griff)
			p.d[K] = v(0.08, -0.2 * wurf2)
			p.d[OR] = v(-0.4 - 0.7 * wurf2, -0.9 * griff + 0.7 * wurf2, -0.15 - 0.75 * wurf2)
			p.d[UR] = v(-1.2 * griff - 0.25)
			p.d[OL] = v(-0.3, -0.2, 0.1)
			p.d[UL] = v(-1.1)
		JUBELN:
			# Beide Arme hoch, zwei Hüpfer je Durchlauf.
			var hupf := absf(FigRig.s(t))
			var hock := 1.0 - hupf
			p.ort.y = 0.2 * hupf * hupf - 0.07 * hock * hock
			p.d[BL].x = -0.42 * hock * hock
			p.d[BR].x = -0.42 * hock * hock
			p.d[SL].x = 0.84 * hock * hock
			p.d[SR].x = 0.84 * hock * hock
			p.d[OL] = v(-2.7, 0, 0.45 + 0.25 * FigRig.s(t * 2.0))
			p.d[OR] = v(-2.7, 0, -0.45 - 0.25 * FigRig.s(t * 2.0 + 0.25))
			p.d[UL].x = -0.35
			p.d[UR].x = -0.35
			p.d[R].x = -0.12
			p.d[K] = v(-0.3, 0.2 * a)
		UMSEHEN:
			_atmen(t, p)
			var blick := FigRig.puls(t, 0.05, 0.25, 0.45) - FigRig.puls(t, 0.5, 0.7, 0.92)
			p.d[K] = v(-0.05, 0.85 * blick)
			p.d[R].y = 0.3 * blick
			p.d[OR] = v(-0.4, 0, -0.5) * absf(blick) + p.d[OR]
			p.d[UR].x -= 1.5 * absf(blick)
		STRECKEN:
			_atmen(t, p)
			var hoch := FigRig.puls(t, 0.15, 0.45, 0.8)
			p.d[R].x -= 0.22 * hoch
			p.d[K].x = -0.4 * hoch
			p.d[OL] += v(-2.5, 0, 0.6) * hoch
			p.d[OR] += v(-2.5, 0, -0.6) * hoch
			p.d[UL].x -= 0.6 * FigRig.puls(t, 0.15, 0.3, 0.55)
			p.d[UR].x -= 0.6 * FigRig.puls(t, 0.15, 0.3, 0.55)
			p.ort.y = 0.0
		STIRN:
			_atmen(t, p)
			var arm := FigRig.puls(t, 0.1, 0.3, 0.75)
			var wisch := FigRig.s(t * 3.0) * arm
			p.d[OR] += v(-1.5, 0.55 + 0.2 * wisch, -0.3) * arm
			p.d[UR].x -= 1.75 * arm
			p.d[K] = v(0.22 * arm, -0.12 * arm + 0.1 * wisch)
			p.d[R].x += 0.1 * arm
			p.d[OL] += v(0.2, 0, 0.5) * arm
			p.d[UL].x -= 1.3 * arm
		SITZEN:
			# Ausruhen am Boden: Beine vor, auf die Hände zurückgestützt.
			p.ort.y = -0.44
			p.d[R] = v(-0.3 + 0.02 * a, 0)
			p.d[K] = v(0.22, 0.25 * FigRig.s(t + 0.3))
			p.d[BL] = v(-1.42, 0, 0.14)
			p.d[BR] = v(-1.1, 0, -0.14)
			p.d[SL] = v(0.2)
			p.d[SR] = v(1.25)
			p.d[OL] = v(0.75, 0, 0.3)
			p.d[OR] = v(0.75, 0, -0.3)
			p.d[UL].x = -0.2
			p.d[UR].x = -0.2
		WACHE:
			# Stramm, der Speer steht senkrecht neben dem Fuß; ab und zu geht der Blick zur Seite.
			var blick2 := FigRig.puls(t, 0.3, 0.42, 0.56) - FigRig.puls(t, 0.68, 0.8, 0.94)
			p.d[R].x = -0.03 + 0.012 * a
			p.d[K].y = 0.6 * blick2
			p.d[OR] = v(-0.62, 0, -0.16)
			p.d[UR] = v(-0.95)
			_halt(p, -PI * 0.5)
			p.d[OL] = v(-0.3, -0.25, 0.12)
			p.d[UL] = v(-1.15)
		MARSCH:
			# Gleichschritt: gestreckte Beine, Speer an der Schulter, Schild vor dem Leib.
			_schritt(t, p, 0.52, 0.45)
			p.d[R] = v(-0.02, 0.05 * a)
			p.d[OR] = v(-0.5, 0, -0.1)
			p.d[UR] = v(-1.05)
			_halt(p, -1.72)
			p.d[OL] = v(-0.35 + 0.12 * a, -0.3, 0.1)
			p.d[UL] = v(-1.15)
		WAFFE_TRAGEN:
			# Locker unterwegs: Speer geschultert, der Schildarm schwingt mit.
			_schritt(t, p, 0.58)
			p.d[R] = v(0.05, 0.08 * a)
			p.d[K].y = -0.05 * a
			p.d[OR] = v(-0.85, 0, -0.1)
			p.d[UR] = v(-1.5)
			_halt(p, -2.15)
			p.d[OL] = v(0.4 * a, 0, 0.08)
			p.d[UL] = v(-0.35)
			p.d[W].z = 0.025 * k
		UEBEN:
			# Übung am Pfahl: Ausfallschritt mit Stoß, dann den Schild hoch.
			var stoss := FigRig.puls(t, 0.12, 0.3, 0.5)
			var deck := FigRig.puls(t, 0.52, 0.7, 0.96)
			p.d[R] = v(0.12 + 0.22 * stoss - 0.1 * deck, -0.35 + 0.3 * stoss)
			p.d[K] = v(0, 0.3 - 0.25 * stoss)
			p.d[OR] = v(0.25 - 1.5 * stoss, 0.1, -0.15)
			p.d[UR] = v(-1.3 + 1.15 * stoss)
			_halt(p, -0.2 + 0.25 * stoss)
			p.d[OL] = v(-0.6 - 0.5 * deck, -0.5 - 0.5 * deck, 0.1)
			p.d[UL] = v(-1.2 - 0.3 * deck)
			p.d[BL] = v(-0.45 - 0.4 * stoss, 0, 0.1)
			p.d[SL] = v(0.5 + 0.35 * stoss)
			p.d[BR] = v(0.4 + 0.15 * stoss, 0, -0.1)
			p.d[SR] = v(0.2)
			p.ort = v(0, -0.07 - 0.08 * stoss, 0.14 * stoss)
		ANGRIFF:
			# Schneller Stoß nach vorn aus dem Stand, der Schild bleibt vor der Brust.
			var vor := FigRig.puls(t, 0.4, 0.5, 0.86)
			p.d[R] = v(0.1 + 0.3 * vor, -0.45 + 0.5 * vor)
			p.d[K] = v(-0.05, 0.4 - 0.4 * vor)
			p.d[OR] = v(0.35 - 1.6 * vor, 0.15, -0.2)
			p.d[UR] = v(-1.35 + 1.2 * vor)
			_halt(p, -0.15 + 0.2 * vor)
			p.d[OL] = v(-0.75, -0.75, 0.1)
			p.d[UL] = v(-1.3)
			p.d[BL] = v(-0.4 - 0.5 * vor, 0, 0.1)
			p.d[SL] = v(0.45 + 0.4 * vor)
			p.d[BR] = v(0.35 + 0.25 * vor, 0, -0.1)
			p.d[SR] = v(0.15)
			p.ort = v(0, -0.06 - 0.1 * vor, 0.2 * vor)
		BLOCK:
			# Geduckt hinter dem Schild, bei jedem Treffer ein kurzer Ruck zurück.
			var ruck := FigRig.puls(t, 0.4, 0.46, 0.7)
			p.d[R] = v(0.25 - 0.2 * ruck, -0.3)
			p.d[K] = v(0.05, 0.3)
			p.d[OL] = v(-1.15 + 0.2 * ruck, -1.0, 0.1)
			p.d[UL] = v(-1.45)
			p.d[OR] = v(0.3, 0, -0.3)
			p.d[UR] = v(-1.3)
			_halt(p, -1.25)
			p.d[BL] = v(-0.6, 0, 0.12)
			p.d[SL] = v(0.75)
			p.d[BR] = v(0.35, 0, -0.12)
			p.d[SR] = v(0.5)
			p.ort = v(0, -0.14, -0.05 * ruck)
		WINKEN:
			_atmen(t, p)
			p.d[OR] = v(-0.3, 0, -2.35 + 0.1 * a)
			p.d[UR] = v(0, 0, 0)
			p.d[UR].z = -0.45 * FigRig.s(t * 2.0) - 0.3
			p.d[K] = v(-0.1, -0.15)
			p.d[R].z = -0.05
