extends RefCounted
## Spielgeschwindigkeit: die eine Stelle, an der aus der Einstellung (Settings „bot_speed“) ein Zeitfaktor wird.
## Wirkt auf alles, worauf man wartet (Computerzüge, Flüge, Einblendungen, Kamerafahrten), nicht auf Musik,
## Meer und Umgebung, Menüs, Eingaben und Online-Zeitlimits – deshalb kein Engine.time_scale.
## Der Würfelflug selbst dauert immer wie bei „Normal“ (Mattis 23.12.2026), nur die Pausen drumherum werden kürzer.
## Gilt für diesen Rechner. Online führt der Host die Computer, also bestimmt seine Stufe ihren Takt.

## Dauer im Verhältnis zu „Normal“ (Stufen wie Settings.BOT_SPEEDS).
const SCALES := {"slow": 2.0, "normal": 1.0, "fast": 0.5, "very_fast": 0.3}
## Kurze Texte (Bänder, „+n SP“) laufen höchstens so viel schneller, sonst kann man sie nicht lesen.
const TEXT_RATE_MAX := 1.6

## Gewählte Stufe; gesetzt über Settings.apply_speed.
static var stage := "normal"
## Gast im Rückstand zum Host: läuft so schnell wie „Sehr schnell“, bis er aufgeholt hat.
static var catch_up := false


## Faktor für Dauern (kleiner = kürzer).
static func scale() -> float:
	var k: float = SCALES.get(stage, 1.0)
	return minf(k, SCALES.very_fast) if catch_up else k


## Faktor für Bewegungen, die mit delta laufen (größer = schneller).
static func rate() -> float:
	return 1.0 / scale()


## Wie rate(), aber gedeckelt: für Einblendungen mit kurzem Text.
static func text_rate() -> float:
	return minf(rate(), TEXT_RATE_MAX)


## Faktor für Lesezeiten eines Menschen: nie kürzer als bei „Normal“, „Langsam“ verlängert.
static func read_scale() -> float:
	return maxf(1.0, scale())
