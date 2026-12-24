extends RefCounted
## Katalog der Tier-Bibliothek: findet zu jeder Art ihren Körperbau und reicht Mesh, Gerüst, Material,
## Tätigkeiten, Tempo und Schrittlänge durch. Dazu die übliche Besetzung je Lebensraum.
##
##   const Art = preload("res://scripts/aufbau/inhalt/tiere/tier_art.gd")
##   mm.mesh = Art.netz("reh")
##   mi.material_override = Art.material("reh")
##   mm.set_instance_custom_data(i, Color(takt, Art.nummer("reh", "aesen"), keim, 0.0))

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const Vier = preload("res://scripts/aufbau/inhalt/tiere/tier_vier.gd")
const Klein = preload("res://scripts/aufbau/inhalt/tiere/tier_klein.gd")
const Vogel = preload("res://scripts/aufbau/inhalt/tiere/tier_vogel.gd")
const Insekt = preload("res://scripts/aufbau/inhalt/tiere/tier_insekt.gd")

## Körperbau-Module. Jedes bietet: NAMEN, TEMPO, RUHE, GANG, FLUCHT, WACH, LUFT, ARTEN, art(), rig(), netz(),
## tempo(), schritt(), hoehe(), laenge().
const MODULE: Array = [Vier, Klein, Vogel, Insekt]

## Übliche Besetzung je Lebensraum: [Art, Anzahl, als Rudel (ein gemeinsamer Fleck, fliehen zusammen)].
const LEBENSRAUM := {
	"wald": [["reh", 3, true], ["rehbock", 1, false], ["hirsch", 1, false], ["wildschwein", 2, true], ["hase", 2, false], ["fuchs", 1, false], ["eichhoernchen", 2, false], ["schmetterling", 5, true]],
	"fels": [["ziege", 3, true], ["murmeltier", 3, true], ["steinadler", 1, false]],
	"wiese": [["feldhase", 2, false], ["maus", 3, true], ["rebhuhn", 4, true], ["biene", 8, true], ["libelle", 3, true], ["weissling", 3, true]],
	"korn": [["feldhase", 1, false], ["maus", 4, true], ["rebhuhn", 3, true], ["biene", 4, true]],
	"heide": [["kaninchen", 4, true], ["kraehe", 4, true], ["schmetterling", 3, true]],
	"hof": [["kuh", 2, true], ["schwein", 2, true], ["esel", 1, false], ["pferd", 1, false], ["huhn", 5, true], ["hahn", 1, false]],
}

## Wer vor wem flieht, auch ohne Menschen in der Nähe.
const RAEUBER := {
	"fuchs": ["hase", "feldhase", "kaninchen", "maus", "eichhoernchen", "rebhuhn"],
	"steinadler": ["murmeltier", "hase", "feldhase", "kaninchen", "maus"],
}

static var _modul := {}


## Das Körperbau-Modul einer Art (null, wenn es die Art nicht gibt).
static func modul(art: String) -> GDScript:
	if _modul.is_empty():
		for m in MODULE:
			for name in m.ARTEN:
				_modul[name] = m
	return _modul.get(art)


static func gibt(art: String) -> bool:
	return modul(art) != null


static func arten() -> Array:
	modul("")
	return _modul.keys()


## Alle Werte der Art (Maße, Farben, scheu = Fluchtabstand in Metern, zahm).
static func werte(art: String) -> Dictionary:
	return modul(art).art(art)


static func rig(art: String) -> Dictionary:
	return modul(art).rig(art)


static func netz(art: String) -> ArrayMesh:
	return modul(art).netz(art)


static func material(art: String) -> ShaderMaterial:
	return FigRig.material(rig(art))


## Namen der Tätigkeiten in der Reihenfolge ihrer Nummern.
static func namen(art: String) -> Array:
	return modul(art).NAMEN


## Nummer einer Tätigkeit (-1, wenn die Art sie nicht kennt).
static func nummer(art: String, name: String) -> int:
	return namen(art).find(name)


## Empfohlener Takt in Bogenmaß je Sekunde.
static func tempo(art: String, nr: int) -> float:
	return modul(art).tempo(art, nr)


## Weg je Durchlauf in Metern (0 = Tätigkeit am Ort).
static func schritt(art: String, nr: int) -> float:
	return modul(art).schritt(art, nr)


## Höhe des Tiers in Metern.
static func hoehe(art: String) -> float:
	return modul(art).hoehe(art)


## Länge von der Nase bis zum Schwanz in Metern.
static func laenge(art: String) -> float:
	return modul(art).laenge(art)
