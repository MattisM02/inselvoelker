extends RefCounted
## Rohstoffe, Landschaften und Entwicklungskarten: feste Namen und Hilfsfunktionen.
## Rohstoffmengen werden überall als Array mit 5 Zahlen in der Reihenfolge von KEYS geführt.

const WOOD := 0
const BRICK := 1
const WOOL := 2
const GRAIN := 3
const ORE := 4
const COUNT := 5

const ResIcon = preload("res://scripts/core/res_icon.gd")

static var _icons := {}

const KEYS: Array[String] = ["wood", "brick", "wool", "grain", "ore"]
const NAMES: Array[String] = ["Holz", "Lehm", "Wolle", "Getreide", "Erz"]
const COLORS: Array[Color] = [
	Color("#3f6b37"), Color("#a35a3a"), Color("#a9c083"), Color("#d8b96c"), Color("#7f868e"),
]

const TERRAIN_RES := {"forest": WOOD, "hills": BRICK, "pasture": WOOL, "fields": GRAIN, "mountains": ORE}
const TERRAIN_NAMES := {
	"forest": "Wald", "hills": "Hügel", "pasture": "Weideland", "fields": "Ackerland",
	"mountains": "Gebirge", "desert": "Wüste", "sea": "Meer",
}

const DEV_TYPES: Array[String] = ["guard", "road_building", "discovery", "monopoly", "victory_point"]
const DEV_NAMES := {
	"guard": "Wächter", "road_building": "Wegebau", "discovery": "Fund",
	"monopoly": "Handelsmonopol", "victory_point": "Siegpunkt",
}
const DEV_TEXTS := {
	"guard": "Sturm versetzen und 1 Karte ziehen",
	"road_building": "2 Straßen gratis",
	"discovery": "2 beliebige Rohstoffe aus der Bank",
	"monopoly": "Alle geben dir ihre Karten eines Rohstoffs",
	"victory_point": "1 verdeckter Siegpunkt",
}


## Symbol des Rohstoffs (gleiches Motiv in HUD, Karten und auf dem Brett). Für die Oberfläche: unter etwa 32 px
## gezeichnet nimmt es von selbst die vereinfachte kleine Fassung (Mattis 22.12., K-11 bis K-13; res_icon.gd).
static func icon(r: int) -> Texture2D:
	if not _icons.has(r):
		_icons[r] = ResIcon.new(icon_full(r), icon_small(r))
	return _icons[r]


## Volle Fassung als gewöhnliche Textur (auch für 3D).
static func icon_full(r: int) -> Texture2D:
	return load("res://assets/icons/res_%s.svg" % KEYS[r])


## Vereinfachte Fassung für kleine Größen (wenige Flächen, klare Silhouette), auch für Schilder auf dem Brett.
static func icon_small(r: int) -> Texture2D:
	return load("res://assets/icons/res_%s_klein.svg" % KEYS[r])


static func empty() -> Array:
	return [0, 0, 0, 0, 0]


## Wandelt {"wood": 1, ...} in ein Mengen-Array um.
static func from_dict(d: Dictionary) -> Array:
	var a := empty()
	for i in COUNT:
		a[i] = int(d.get(KEYS[i], 0))
	return a


static func total(a: Array) -> int:
	var t := 0
	for v in a:
		t += int(v)
	return t


static func add(a: Array, b: Array) -> Array:
	var r := empty()
	for i in COUNT:
		r[i] = a[i] + b[i]
	return r


static func covers(have: Array, need: Array) -> bool:
	for i in COUNT:
		if have[i] < need[i]:
			return false
	return true


## Kurzer Text wie "1 Holz, 2 Erz".
static func describe(a: Array) -> String:
	var parts: Array[String] = []
	for i in COUNT:
		if a[i] > 0:
			parts.append("%d %s" % [a[i], NAMES[i]])
	return "nichts" if parts.is_empty() else ", ".join(parts)
