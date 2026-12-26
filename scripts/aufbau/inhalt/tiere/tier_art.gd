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

## Gesamtdichte der frei lebenden Tiere: der eine Wert zum Nachstellen. 1.0 = jede Art an jedem Fleck (wie bis
## 26.12.2026), 0.25 = jede Art nur noch an jedem vierten Fleck, also ein Viertel so viele Tiere.
## Kommt eine Art vor, dann in ihrer üblichen Zahl: ein Rudel bleibt ein Rudel, ein Schwarm ein Schwarm.
## Ganz leer bleibt kein Fleck: Würfelt er niemanden, lebt dort eine der gewöhnlichen Arten.
## Gewürfelt wird aus dem Keim des Lebens, also auf jedem Gerät gleich. TierLeben.dichte übernimmt den Wert.
const DICHTE := 0.25
## Lebensräume mit zahmen Tieren: immer voll besetzt, die Dichte gilt dort nicht.
const DICHTE_VOLL: Array = ["hof"]

## Übliche Besetzung je Lebensraum: [Art, Anzahl, als Rudel (ein gemeinsamer Fleck, fliehen zusammen)].
## Ein vierter Wert macht eine Art selten: Anteil der Flecken (0..1), an denen sie überhaupt vorkommt.
## Das Spiel besiedelt wald, fels, wiese, korn, heide und teich aus dieser Liste; hof und bergwald sind frei.
const LEBENSRAUM := {
	"wald": [["reh", 3, true], ["kitz", 1, false], ["rehbock", 1, false], ["hirsch", 1, false], ["wildschwein", 2, true], ["frischling", 3, true], ["dachs", 1, false], ["hase", 2, false], ["fuchs", 1, false], ["eichhoernchen", 2, false], ["igel", 1, false], ["schmetterling", 5, true], ["hirschkuh", 2, true, 0.45], ["wolf", 1, false, 0.2], ["amsel", 1, false, 0.6], ["eule", 1, false, 0.35], ["auerhahn", 1, false, 0.25], ["marder", 1, false, 0.3], ["admiral", 2, true, 0.4]],
	"fels": [["ziege", 3, true], ["steinbock", 1, false], ["murmeltier", 3, true], ["wiesel", 1, false], ["steinadler", 1, false]],
	"wiese": [["feldhase", 2, false], ["maus", 3, true], ["rebhuhn", 4, true], ["storch", 1, false], ["bussard", 1, false], ["biene", 8, true], ["hummel", 3, true], ["libelle", 3, true], ["weissling", 3, true], ["zitronenfalter", 2, true], ["kranich", 2, true, 0.3], ["spatz", 3, true, 0.5], ["marienkaefer", 3, true, 0.6]],
	"korn": [["feldhase", 1, false], ["maus", 4, true], ["rebhuhn", 3, true], ["fasan", 2, false], ["biene", 4, true], ["spatz", 4, true, 0.6], ["elster", 1, false, 0.4]],
	"heide": [["schaf", 5, true], ["lamm", 2, true], ["widder", 1, false], ["heidschnucke", 3, true], ["kaninchen", 4, true], ["kraehe", 4, true], ["schmetterling", 3, true], ["blaeuling", 3, true], ["falke", 1, false, 0.4], ["pfauenauge", 2, true, 0.5]],
	"hof": [["kuh", 2, true], ["kalb", 1, false], ["rind", 1, false], ["ochse", 1, false], ["schwein", 2, true], ["ferkel", 3, true], ["hausziege", 2, true], ["ziegenbock", 1, false], ["zicklein", 2, true], ["pony", 1, false], ["esel", 1, false], ["pferd", 1, false], ["fohlen", 1, false], ["hund", 1, false], ["katze", 1, false], ["gans", 3, true], ["taube", 4, true], ["huhn", 5, true], ["hahn", 1, false], ["kueken", 4, true], ["spatz", 4, true], ["elster", 1, false], ["marienkaefer", 3, true]],
	"bergwald": [["hirschkuh", 3, true], ["hirsch", 1, false], ["wolf", 1, false], ["dachs", 1, false], ["eichhoernchen", 2, false], ["auerhahn", 1, false], ["eule", 1, false], ["amsel", 2, false], ["falke", 1, false], ["marder", 1, false], ["admiral", 3, true], ["pfauenauge", 3, true]],
	"teich": [["ente", 3, true], ["erpel", 1, false], ["gans", 2, true], ["frosch", 4, true], ["libelle", 4, true], ["reiher", 1, false, 0.5], ["schwan", 2, true, 0.35], ["kroete", 2, true, 0.5], ["biber", 1, false, 0.3], ["otter", 1, false, 0.25]],
	"weiher": [["schwan", 2, true], ["reiher", 1, false], ["kranich", 2, true], ["ente", 2, true], ["frosch", 3, true], ["libelle", 3, true], ["biber", 2, true], ["otter", 1, false], ["kroete", 3, true]],
}

## Empfehlung für den Kern: Arten, die in einer Landschaft des Aufbaus frei im Gelände stehen können
## (ohne Hof und Teich; ohne die zahmen Hoftiere). Reihenfolge = häufig zuerst.
const BIOM := {
	"wiese": ["feldhase", "maus", "rebhuhn", "storch", "bussard", "biene", "hummel", "weissling", "zitronenfalter", "libelle", "kranich", "spatz", "marienkaefer"],
	"wald": ["reh", "kitz", "rehbock", "hirsch", "hirschkuh", "wildschwein", "frischling", "dachs", "hase", "fuchs", "eichhoernchen", "igel", "schmetterling", "amsel", "eule", "auerhahn", "marder", "admiral", "wolf"],
	"fels": ["ziege", "steinbock", "murmeltier", "wiesel", "steinadler", "wolf"],
	"lehm": ["kaninchen", "wiesel", "kraehe", "igel"],
	"korn": ["feldhase", "maus", "rebhuhn", "fasan", "biene", "spatz", "elster"],
	"heide": ["schaf", "lamm", "widder", "heidschnucke", "kaninchen", "kraehe", "schmetterling", "blaeuling", "falke", "pfauenauge"],
}

## Wer vor wem flieht, auch ohne Menschen in der Nähe.
const RAEUBER := {
	"wolf": ["reh", "kitz", "rehbock", "hirschkuh", "frischling", "hase", "feldhase", "kaninchen", "murmeltier"],
	"fuchs": ["hase", "feldhase", "kaninchen", "maus", "eichhoernchen", "rebhuhn", "fasan", "igel"],
	"steinadler": ["murmeltier", "hase", "feldhase", "kaninchen", "maus", "wiesel"],
	"bussard": ["maus", "feldhase", "rebhuhn", "frosch"],
	"falke": ["maus", "spatz"],
	"eule": ["maus"],
	"reiher": ["frosch", "kroete"],
	"marder": ["eichhoernchen", "maus"],
	"otter": ["frosch", "kroete"],
	"wiesel": ["maus"],
	"katze": ["maus", "taube"],
	"storch": ["frosch"],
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
