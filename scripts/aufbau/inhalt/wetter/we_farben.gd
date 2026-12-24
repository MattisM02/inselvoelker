extends RefCounted
## Aufbau-Inhalt, Wetter: Farben und Verläufe für Tageszeit, Wetter und Jahreszeit.
## Alles warm gedämpft wie in docs/stil.md; der Stützpunkt 17 Uhr ist das Licht der Stilrichtlinie
## (Sonne #ffd3a3, Stärke 2,15). Die Nacht ist blau-violett und nie schwarz: Das Dorf bleibt lesbar.

## Stützpunkte des Tages: Stunde, Himmel oben, Himmel am Horizont, Sonnenlicht, Sonnenstärke,
## Umgebungslicht, Stärke des Umgebungslichts. Gilt für Sonnenaufgang 6 Uhr und Untergang 20 Uhr;
## we_himmel.gd verschiebt die Stunden mit der Jahreszeit.
const TAG: Array = [
	[0.0, "#1c2542", "#3b4668", "#ffb27a", 0.0, "#5c6a96", 0.62],
	[4.6, "#222b4c", "#4d4f74", "#ffb27a", 0.0, "#5f6b96", 0.62],
	[6.0, "#566f9c", "#f0b890", "#ffae78", 0.55, "#b4a4a8", 0.5],
	[7.2, "#7ea3c6", "#f6d4b0", "#ffc592", 1.45, "#e0d2c4", 0.44],
	[9.5, "#86b0d2", "#f3e3cc", "#ffe2c0", 1.9, "#f0e6d6", 0.4],
	[13.0, "#7fb0d6", "#f1e8d4", "#fff0da", 1.75, "#f2ead8", 0.38],
	[17.0, "#8db3cf", "#f2e0c6", "#ffd3a3", 2.15, "#f6e4cc", 0.42],
	[19.0, "#7b8fba", "#f6bd8e", "#ffa468", 1.35, "#e2c8b4", 0.46],
	[20.0, "#58669a", "#ee9f7a", "#ff9460", 0.5, "#ac98a6", 0.5],
	[21.2, "#2c3559", "#77617f", "#ff9460", 0.0, "#66709a", 0.6],
	[24.0, "#1c2542", "#3b4668", "#ffb27a", 0.0, "#5c6a96", 0.62],
]

const BODEN_TAG := Color("#6f8356")
const BODEN_NACHT := Color("#252c3a")
const MOND := Color("#b4c4e6")
const MOND_SCHEIBE := Color("#f3efdc")
const BLITZ := Color("#e2eaff")
## Bedeckter Himmel bei Regen und Sturm (wird mit der Tageshelligkeit abgedunkelt).
const BEDECKT_OBEN := Color("#8f97a3")
const BEDECKT_HORIZONT := Color("#c2c1ba")
const WOLKE_HELL := Color("#fbf6ec")
const WOLKE_SCHATTEN := Color("#cfd3dc")
const WOLKE_REGEN := Color("#8b8f99")
const REGEN := Color("#d3dde8")
const SCHNEE := Color("#ffffff")
const SCHNEEDECKE := Color("#dfe4ea")
const FENSTER_TAG := Color("#4b3b30")
const FENSTER_NACHT := Color("#ffc878")
const FLAMME := Color("#ffb347")
const FLAMME_KERN := Color("#fff0b0")
const FACKEL_LICHT := Color("#ffb066")
const HOLZ := Color("#7a5a3c")
const STEIN := Color("#8f8a80")

const JAHRESZEITEN: Array = ["fruehling", "sommer", "herbst", "winter"]
## Je Jahreszeit: Ton für alles Grüne, Stärke der Umfärbung, höchster Sonnenstand (Grad),
## Sonnenaufgang, Sonnenuntergang (Stunde).
const SAISON := {
	"fruehling": [Color("#badc6c"), 0.5, 50.0, 6.0, 20.0],
	"sommer": [Color("#8fb85a"), 0.0, 58.0, 5.2, 21.0],
	"herbst": [Color("#d98a34"), 0.85, 40.0, 7.0, 19.0],
	"winter": [Color("#a68e6a"), 1.0, 28.0, 8.0, 17.0],
}


## Farben und Stärken zur Stunde t (0..24), bezogen auf den Normtag (Aufgang 6, Untergang 20).
## Liefert {oben, horizont, sonne, sonne_staerke, umgebung, umgebung_staerke}.
static func tag(t: float) -> Dictionary:
	t = fposmod(t, 24.0)
	var a: Array = TAG[0]
	var b: Array = TAG[TAG.size() - 1]
	for i in TAG.size() - 1:
		if t >= float(TAG[i][0]) and t <= float(TAG[i + 1][0]):
			a = TAG[i]
			b = TAG[i + 1]
			break
	var spanne := float(b[0]) - float(a[0])
	var k := 0.0 if spanne <= 0.0 else (t - float(a[0])) / spanne
	k = k * k * (3.0 - 2.0 * k)
	return {
		"oben": Color(a[1]).lerp(Color(b[1]), k),
		"horizont": Color(a[2]).lerp(Color(b[2]), k),
		"sonne": Color(a[3]).lerp(Color(b[3]), k),
		"sonne_staerke": lerpf(a[4], b[4], k),
		"umgebung": Color(a[5]).lerp(Color(b[5]), k),
		"umgebung_staerke": lerpf(a[6], b[6], k),
	}


## Werte der Jahreszeit j (0 Frühling, 1 Sommer, 2 Herbst, 3 Winter; Zwischenwerte gleiten, 4 = 0).
## Liefert {ton, staerke, sonnenhoehe, aufgang, untergang}.
static func saison(j: float) -> Dictionary:
	j = fposmod(j, 4.0)
	var i := int(floor(j))
	var a: Array = SAISON[JAHRESZEITEN[i]]
	var b: Array = SAISON[JAHRESZEITEN[(i + 1) % 4]]
	var k := j - float(i)
	k = k * k * (3.0 - 2.0 * k)
	# Ohne Umfärbung (Sommer) zählt der Ton nicht: Er gleitet dann nicht sichtbar durch Fremdfarben.
	var sa: float = a[1]
	var sb: float = b[1]
	var ton: Color = a[0]
	var gewicht := sa * (1.0 - k) + sb * k
	if gewicht > 0.0001:
		ton = (a[0] as Color).lerp(b[0], (sb * k) / gewicht)
	return {
		"ton": ton,
		"staerke": lerpf(sa, sb, k),
		"sonnenhoehe": lerpf(a[2], b[2], k),
		"aufgang": lerpf(a[3], b[3], k),
		"untergang": lerpf(a[4], b[4], k),
	}


## Helligkeit einer Farbe, wie das Auge sie sieht (0..1).
static func helligkeit(c: Color) -> float:
	return c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
