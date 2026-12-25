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
	"reden", "feierabend",
	"bogen", "spaehen", "horn",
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
const REDEN := 23
const FEIERABEND := 24
## Truppen (Fassung 3): Bogenschuss, Spähen auf einem Knie, Hornsignal.
const BOGEN := 25
const SPAEHEN := 26
const HORN := 27

## Empfohlener Takt in Bogenmaß je Sekunde (INSTANCE_CUSTOM.x += TEMPO * delta). Gehen und Laufen besser nach
## dem Weg takten: x += Strecke / SCHRITT[...] * TAU, dann rutschen die Füße nicht.
const TEMPO: Array = [
	1.6, 8.6, 3.3, 6.0, 2.85, 2.17, 3.7, 1.96, 3.93,
	1.2, 7.4, 4.4,
	4.2, 7.0, 1.3, 1.5, 1.7, 1.0, 12.0,
	7.6, 5.0, 2.4, 2.1,
	2.0, 1.4,
	2.4, 1.1, 1.8,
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
## Weitere Augenblicke für Gang und Kampf (nicht in EREIGNISSE, damit der Ton-Bus sie erst zuordnen kann):
## „tritt“ = eine Ferse setzt auf, „stoss“ = der Speer trifft, „parade“ = ein Hieb prallt am Schild ab,
## „landung“ = nach dem Sprung wieder am Boden, „wurf“ = die Saat fliegt. Alle auf Stützstellen (n/64).
## AUGENBLICKE enthält zusätzlich alle EREIGNISSE; abfragen mit augenblicke(nr, takt_alt, takt_neu).
const MEHR_AUGENBLICKE := {
	GEHEN: [[0.0, "tritt"], [0.5, "tritt"]],
	LAUFEN: [[0.0, "tritt"], [0.5, "tritt"]],
	MARSCH: [[0.0, "tritt"], [0.5, "tritt"]],
	WAFFE_TRAGEN: [[0.0, "tritt"], [0.5, "tritt"]],
	SAEEN: [[0.0, "tritt"], [0.40625, "wurf"], [0.5, "tritt"]],
	JUBELN: [[0.34375, "landung"], [0.84375, "landung"]],
	ANGRIFF: [[0.5, "stoss"]],
	BLOCK: [[0.4375, "parade"]],
	UEBEN: [[0.25, "stoss"], [0.40625, "stoss"]],
	BOGEN: [[BOGEN_SCHUSS, "schuss"]],
	HORN: [[HORN_TON, "horn"]],
}
## Bogen: In dieser Phase löst sich der Pfeil (die Sehne schnellt vor, die Zughand zurück).
const BOGEN_SCHUSS := 0.6875
## Horn: Ab hier bläst der Späher (bis etwa 0,72).
const HORN_TON := 0.25
static var _augenblicke := {}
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
const RUHE: Array = [WARTEN, UMSEHEN, REDEN, STRECKEN, WARTEN, STIRN, UMSEHEN, REDEN]

# Werkzeuge (UV2.x der Ecken)
const WZ_AXT := 1
const WZ_HACKE := 2
const WZ_SPATEN := 3
const WZ_SICHEL := 4
const WZ_SCHERE := 5
const WZ_HAMMER := 6
const WZ_SAAT := 7
const WZ_KIEPE := 8
## Truppen: Pfeil in der Zughand (aufgelegt), voller Auszug (Pfeil und gespannte Sehne), Horn am Mund.
const WZ_PFEIL := 9
const WZ_ZUG := 10
const WZ_HORN := 11
## Umgekehrt: Ein Teil mit UV2.x = WZ_NICHT + n ist immer sichtbar, AUSSER die Tätigkeit zeigt Werkzeug n
## (die ruhende Sehne verschwindet im vollen Auszug, das Horn am Gürtel, solange es geblasen wird).
const WZ_NICHT := 32
const WZ_MAX := WZ_NICHT + WZ_HORN

## Bogen in der linken Hand, Maße im Raum der Hand (Ruhepose): Griff, halbe Länge, Abstand der ruhenden Sehne
## vom Griff, Abstand der Pfeilnocke im vollen Auszug. Die Sehne liegt in Richtung bogen_sehne() vom Griff:
## schräg nach oben außen, damit sie am hängenden Arm vorbeiläuft.
const BOGEN_GRIFF := Vector3(SCHULTER, 0.535, 0.0)
const BOGEN_HALB := 0.56
const BOGEN_SEHNE := 0.15
const BOGEN_AUSZUG := 0.54
const BOGEN_KANT := 0.9
## Pfeilnocke im Raum der rechten Hand (zwischen den Fingern); der Schaft zeigt in der Ruhepose nach +Z.
const PFEIL_NOCKE := Vector3(-SCHULTER, 0.52, 0.0)
const PFEIL_LANG := 0.66
## Mundstück des Horns im Raum der rechten Hand; der Schalltrichter zeigt nach +Z und biegt nach -Y.
const HORN_MUND := Vector3(-SCHULTER, 0.535, -0.05)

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


## Wie ereignisse(), aber mit den Augenblicken für Gang und Kampf (MEHR_AUGENBLICKE).
static func augenblicke(nr: int, takt_alt: float, takt_neu: float) -> Array:
	var aus := ereignisse(nr, takt_alt, takt_neu)
	for e in MEHR_AUGENBLICKE.get(nr, []):
		var faellig := float(e[0]) * TAU
		faellig += ceilf((takt_alt - faellig) / TAU) * TAU
		if faellig <= takt_alt:
			faellig += TAU
		if faellig <= takt_neu:
			aus.append(e[1])
	return aus


## Alle Augenblicke einer Tätigkeit, nach Phase geordnet: EREIGNISSE und MEHR_AUGENBLICKE zusammen.
static func alle_augenblicke(nr: int) -> Array:
	var alle: Array = (EREIGNISSE.get(nr, []) as Array) + (MEHR_AUGENBLICKE.get(nr, []) as Array)
	alle.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return alle


## Richtung vom Bogengriff zur Sehne im Raum der linken Hand (Ruhepose).
static func bogen_sehne() -> Vector3:
	return Vector3(sin(BOGEN_KANT), cos(BOGEN_KANT), 0.0)


## Nummer einer Tätigkeit zu ihrem Namen (-1, wenn unbekannt).
static func nummer(name: String) -> int:
	return NAMEN.find(name)


static func v(x: float, y := 0.0, z := 0.0) -> Vector3:
	return Vector3(x, y, z)


## Richtet Werkzeug oder Speer in der rechten Hand aus: summe ist der Winkel des Stiels zur Blickrichtung
## (0 = waagrecht nach vorn, -PI/2 = senkrecht nach oben, > 0 = nach unten), gleich wie der Arm gerade steht.
static func _halt(p: FigRig.Pose, summe: float) -> void:
	p.d[HR].x = summe - (p.d[R].x + p.d[OR].x + p.d[UR].x)


## Sohlenpunkte (Ferse, Spitze) in der Ruhepose, je Seite gespiegelt.
const SOHLE: Array = [Vector3(0.11, 0, -0.095), Vector3(0.11, 0, 0.175)]
## Tätigkeiten mit Flugphase: hier wird die Figur nur angehoben, nie auf den Boden gezogen.
const SPRUNG: Array = [JUBELN, LAUFEN]
## Tätigkeiten, die fig_arbeit.gd aus Werkzeugbahn und Standfüßen rechnet.
const ARBEIT: Array = [AXT, TRAGEN, HACKE, SPATEN, SICHEL, SCHERE, HAMMER]
## Tätigkeiten, die fig_gang.gd mit festen Füßen rechnet (Gang, Ruhe, Feiern, Kampf). Nur Sitzen bleibt in _roh.
const LOESER: Array = [
	WARTEN, GEHEN, WACHE, MARSCH, UEBEN, SAEEN, JUBELN, UMSEHEN, STRECKEN, STIRN, LAUFEN, WAFFE_TRAGEN, ANGRIFF,
	BLOCK, WINKEN, REDEN, FEIERABEND, BOGEN, SPAEHEN, HORN,
]

static var _arbeit: GDScript = null
static var _gang: GDScript = null


static func pose(nr: int, t: float, p: FigRig.Pose) -> void:
	if nr in ARBEIT:
		# Abbau und Arbeit: Werkzeugbahn und feste Füße, vorab durchgerechnet (fig_arbeit.gd).
		if _arbeit == null:
			_arbeit = load("res://scripts/aufbau/inhalt/figuren/fig_arbeit.gd")
		_arbeit.pose(nr, t, p)
		return
	if nr in LOESER:
		# Gang, Ruhe und Kampf: feste Füße, Gewicht und Nachschwingen, vorab durchgerechnet (fig_gang.gd).
		if _gang == null:
			_gang = load("res://scripts/aufbau/inhalt/figuren/fig_gang.gd")
		_gang.pose(nr, t, p)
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
	match nr:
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
