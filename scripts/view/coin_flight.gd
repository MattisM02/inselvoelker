extends RefCounted
## Bewegung einer fliegenden Rohstoffmünze, an einer Stelle für das klassische Spiel (fx.gd) und das Archipel
## (a_hud.gd): Bahn, Tempo, Größe, Neigung und Schatten hängen nur vom Fortschritt k (0..1) ab. So sieht jeder Flug
## gleich aus und bleibt bei jeder Bildrate und jedem Spieltempo ruckfrei (das Tempo ändert nur, wie schnell k läuft).

## Aufgehen in der Anzeige nach der Ruhezeit: Die Münze sinkt in das Symbol der Anzeige (sink) und wird zu ihm.
const MERGE_SECONDS := 0.13
## Bogenhöhe (logische Bildpunkte): Anteil der Strecke, mit Grenzen.
const ARC_SHARE := 0.22
const ARC_MIN := 36.0
const ARC_MAX := 110.0
## Wartende Münzen am selben Ziel liegen als kleiner, flacher Stapel: jede weitere ein Stück zur Seite (Anteil ihres
## Durchmessers), höchstens STACK_SHOWN versetzt sichtbar – weitere liegen genau auf der obersten und verschmelzen.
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


## Einsinken in das Symbol der Anzeige, m = 0..1: Anteil des Wegs von der ruhenden Münze (Lage im Stapel, Ruhegröße)
## zum Symbol (seine Mitte, seine Größe). Die Münze bleibt dabei deckend und zeigt dasselbe Bild wie das Symbol:
## Bei m = 1 liegt sie deckungsgleich darauf, im selben Bild übernimmt das Symbol (pulse) und die Zahl springt.
static func sink(m: float) -> float:
	return smoothstep(0.0, 1.0, clampf(m, 0.0, 1.0))


## Puls des Symbols, in dem eine Münze aufgegangen ist: so lange dauert er, so viel größer wird es höchstens.
const PULSE_SECONDS := 0.3
const PULSE := 0.2


## Größenzuwachs des Symbols, x = Anteil der Pulszeit: beginnt bei 0 (schließt ohne Sprung an die eingesunkene
## Münze an), schwillt kurz an (höchstens etwa PULSE · 0,58) und klingt weich auf 0 aus.
static func pulse(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return PULSE * sin(x * PI) * (1.0 - x)


## Glanz des Symbols nach einer Änderung, x = Anteil der Leuchtzeit: steigt weich an statt aufzublitzen, klingt aus.
static func glow(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return smoothstep(0.0, 0.16, x) * (1.0 - x)


## Schatten unter der Münze: (Versatz nach unten in Bildpunkten, Größenfaktor, Deckkraft). Je höher, desto weiter
## weg, kleiner und blasser.
static func shadow(h: float) -> Vector3:
	return Vector3(3.0 + 13.0 * h, 1.0 - 0.18 * h, 0.3 - 0.14 * h)


## Versatz der Münze auf Platz rank eines Stapels (0 = unten, Kommazahlen beim Nachrücken), d = Durchmesser der
## ruhenden Münze, room = freier Platz (Bildpunkte) links neben der ruhenden Münze. Der Stapel wächst nur zur Seite, weg
## von der Zahl rechts daneben, und nie weiter als room: Er deckt nie die Zeile darüber oder darunter, die eigene Zahl
## oder die Nachbarmünze in der Hand zu. Ab Platz STACK_SHOWN − 1 liegen alle weiteren auf der obersten.
static func stack_offset(rank: float, d: float, room := INF) -> Vector2:
	var step := minf(STACK_STEP * d, maxf(room, 0.0) / (STACK_SHOWN - 1))
	return Vector2(-clampf(rank, 0.0, STACK_SHOWN - 1) * step, 0.0)
