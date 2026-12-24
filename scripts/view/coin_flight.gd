extends RefCounted
## Bewegung einer fliegenden Rohstoffmünze, an einer Stelle für das klassische Spiel (fx.gd) und das Archipel
## (a_hud.gd): Bahn, Tempo, Größe, Neigung und Schatten hängen nur vom Fortschritt k (0..1) ab. So sieht jeder Flug
## gleich aus und bleibt bei jeder Bildrate und jedem Spieltempo ruckfrei (das Tempo ändert nur, wie schnell k läuft).

## Hineingleiten nach der Ruhezeit: Die Münze gleitet von ihrem Platz neben dem Symbol der Anzeige in das Symbol
## (sink) und wird zu ihm.
const MERGE_SECONDS := 0.16
## Bogenhöhe (logische Bildpunkte): Anteil der Strecke, mit Grenzen.
const ARC_SHARE := 0.22
const ARC_MIN := 36.0
const ARC_MAX := 110.0
## Eine angekommene Münze wartet in der Größe des Symbols dicht neben ihm: um NEAR ihres Durchmessers zur Seite
## gerückt (nur so weit Platz ist). Weitere am selben Ziel legen sich als kleiner, flacher Stapel darauf, jede ein
## Stück näher am Symbol (Anteil des Durchmessers), höchstens STACK_SHOWN versetzt sichtbar – weitere liegen genau
## auf der obersten.
const NEAR := 0.55
const STACK_STEP := 0.14
const STACK_SHOWN := 3


## Weg-Anteil zum Fortschritt k: startet und landet ohne Ruck (Tempo und Beschleunigung 0 an beiden Enden), am
## schnellsten bei 40 % – die Münze hebt zügig ab und gleitet lang aus. (Tempo ∝ k²·(1−k)³.)
static func glide(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return k * k * k * (20.0 + k * (-45.0 + k * (36.0 - 10.0 * k)))


## Flughöhe 0..1 über der geraden Strecke (0 an Start und Ziel).
static func height(k: float) -> float:
	return sin(glide(k) * PI)


## Punkt auf dem Bogen von from nach to.
static func pos(from: Vector2, to: Vector2, k: float) -> Vector2:
	var e := glide(k)
	var lift := clampf(from.distance_to(to) * ARC_SHARE, ARC_MIN, ARC_MAX)
	var ctrl := from + Vector2((to.x - from.x) * 0.2, -lift)
	return from.lerp(ctrl, e).lerp(ctrl.lerp(to, e), e)


## Größe: ploppt am Feld auf (leicht über das Ziel hinaus), kommt in der Luft etwas näher und schrumpft weich auf
## die Größe am Ziel (rest).
static func size(k: float, rest: float) -> float:
	var p := clampf(k / 0.2, 0.0, 1.0) - 1.0
	var pop := 1.0 + 2.4 * p * p * p + 1.4 * p * p  # 0 → 1 mit kleinem Überschwinger
	var air := 1.0 + 0.14 * height(k)
	return lerpf(0.3, 1.0, pop) * lerpf(air, rest, smoothstep(0.45, 1.0, k))


static func alpha(k: float) -> float:
	return clampf(k / 0.07, 0.0, 1.0)


## Neigung in Flugrichtung (Bogenmaß), am Ziel wieder gerade.
static func lean(k: float, from: Vector2, to: Vector2) -> float:
	return height(k) * 0.18 * (1.0 if to.x >= from.x else -1.0)


## Nachfedern nach der Landung: so viel größer wird die Münze dabei höchstens.
const REST_PULSE := 0.1


## Ruhen am Ziel, x = Anteil der Ruhezeit: (Versatz nach oben in Bildpunkten, Größenfaktor). Kurzes Nachfedern
## nach der Landung, dann ruhig.
static func rest(x: float) -> Vector2:
	x = clampf(x, 0.0, 1.0)
	var s := sin(x * PI)
	var settle := sin(minf(1.0, x * 3.0) * PI) * (1.0 - minf(1.0, x * 3.0))
	return Vector2(2.0 * s * s, 1.0 + REST_PULSE * settle)


## Aufgehen ohne Symbol am Ziel (nur die Tafel, verdeckte Rohstoffe), m = 0..1: (Weg-Anteil zur Mitte,
## Größenfaktor, Deckkraft).
static func merge(m: float) -> Vector3:
	m = clampf(m, 0.0, 1.0)
	var mm := m * m
	return Vector3(smoothstep(0.0, 1.0, m), lerpf(1.0, 0.55, mm), 1.0 - mm)


## Hineingleiten in das Symbol der Anzeige, m = 0..1: Anteil des Wegs von der wartenden Münze (ihr Platz neben dem
## Symbol) zum Symbol (seine Mitte, seine Größe). Tempo und Beschleunigung sind an beiden Enden 0: Die Münze löst sich
## ohne Ruck und kommt ohne Einrasten an. Sie bleibt deckend und zeigt dasselbe Bild wie das Symbol: Bei m = 1 liegt
## sie ein Bild lang deckungsgleich darauf, im nächsten übernimmt das Symbol (pulse) und die Zahl springt.
static func sink(m: float) -> float:
	m = clampf(m, 0.0, 1.0)
	return m * m * m * (10.0 + m * (-15.0 + 6.0 * m))


## Puls des Symbols, in dem eine Münze aufgegangen ist: so lange dauert er, so viel größer wird es höchstens.
const PULSE_SECONDS := 0.3
const PULSE := 0.2


## Größenzuwachs des Symbols, x = Anteil der Pulszeit: beginnt bei 0 und ohne Tempo (schließt ohne Sprung und ohne
## Ruck an die deckungsgleich angekommene Münze an), schwillt an (höchstens PULSE · 0,58 bei 40 % der Zeit) und
## klingt weich auf 0 aus.
static func pulse(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	var y := 1.0 - x
	return PULSE * 0.58 / 0.03456 * x * x * y * y * y


## Rest eines Pulses, der noch lief, als der nächste begann (zweite Münze kurz nach der ersten), x = Anteil der
## neuen Pulszeit: beginnt bei 1 ohne Tempo und klingt auf 0 aus. So springt die Größe des Symbols nie.
static func pulse_rest(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	var y := 1.0 - x
	return y * y * y * (1.0 + 3.0 * x)


## So lange liegt das Bild der angekommenen Münze noch über dem Symbol und blendet aus (landed), während ein zuvor
## leeres Symbol darunter Farbe annimmt: Im Bild der Übergabe ändert sich so kein einziger Bildpunkt.
const LAND_SECONDS := 0.12


## Deckkraft des Bilds der angekommenen Münze über dem Symbol, x = Anteil von LAND_SECONDS: 1 im Bild der Übergabe.
static func landed(x: float) -> float:
	return 1.0 - smoothstep(0.0, 1.0, clampf(x, 0.0, 1.0))


## Glanz des Symbols nach einer Änderung, x = Anteil der Leuchtzeit: steigt weich an statt aufzublitzen, klingt aus.
static func glow(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return smoothstep(0.0, 0.16, x) * (1.0 - x)


## Schatten unter der Münze: (Versatz nach unten in Bildpunkten, Größenfaktor, Deckkraft). Je höher, desto weiter
## weg, kleiner und blasser.
static func shadow(h: float) -> Vector3:
	return Vector3(3.0 + 13.0 * h, 1.0 - 0.18 * h, 0.3 - 0.14 * h)


## Versatz der wartenden Münze auf Platz rank (0 = die erste, unten) gegenüber dem Symbol, d = Durchmesser des
## Symbols, room = freier Platz (Bildpunkte) links neben dem Symbol, lift = freier Platz schräg nach oben (0 = keiner:
## die Zeile darüber gehört einem anderen Rohstoff). Die erste liegt am weitesten weg (NEAR · d, höchstens room), jede
## weitere ein Stück näher am Symbol. Nie weiter als room und lift: Die wartende Münze deckt nie die Zeile darüber
## oder darunter, die eigene Zahl oder die Nachbarmünze in der Hand zu. Ab Platz STACK_SHOWN − 1 liegen alle
## weiteren auf der obersten.
static func stack_offset(rank: float, d: float, room := INF, lift := 0.0) -> Vector2:
	var reach := minf(NEAR * d, maxf(room, 0.0))
	if reach <= 0.0:
		return Vector2.ZERO
	var step := minf(STACK_STEP * d, reach / STACK_SHOWN)
	var x := reach - clampf(rank, 0.0, STACK_SHOWN - 1) * step
	return Vector2(-x, -maxf(lift, 0.0) * x / reach)
