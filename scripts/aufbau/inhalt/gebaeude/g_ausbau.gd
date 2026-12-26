extends RefCounted
## Aufbau-Inhalt, Gebäude: die Ausbau-Stufen (sichtbare Aufwertung). Verteiler für gebaeude.gd: baut das Modell
## eines Typs in der Ausbau-Stufe 2 und höher; Stufe 1 ist immer das Modell aus Gebaeude.mesh().
##
## STUFEN nennt je Typ die höchste Ausbau-Stufe mit eigenem Modell (so viele, wie der Kern in data/dorf.json über
## „up“ anbietet). Typen, die hier fehlen, haben keinen Ausbau (max_ausbau = 1).

const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")
const Wehr = preload("res://scripts/aufbau/inhalt/gebaeude/g_ausbau_wehr.gd")
const Rathaus = preload("res://scripts/aufbau/inhalt/gebaeude/g_ausbau_rathaus.gd")
const Wohnen = preload("res://scripts/aufbau/inhalt/gebaeude/g_ausbau_wohnen.gd")
const Arbeit = preload("res://scripts/aufbau/inhalt/gebaeude/g_ausbau_arbeit.gd")

const STUFEN := {
	"dorfplatz": 5,
	"wachturm": 3,
	"steinturm": 3,
	"bogenturm": 3,
	"huette": 3,
	"bauernkate": 3,
	"reihenhaus": 3,
	"rundhaus": 3,
	"stadthaus": 3,
	"herrenhaus": 3,
	"acker": 3,
	"pferch": 3,
	"schmiede": 3,
	"schildmacherei": 3,
	"goepel": 3,
}

## Was die Stufen zeigen (für Demo und Doku), je Typ ab Stufe 2.
const BESCHREIBUNG := {
	"dorfplatz": ["Obergeschoss, Vorbau, größeres Glockentürmchen", "Laubengang und Uhrturm", "Treppengiebel, Balkon, Spitzhelm", "Prachtbau: Terrasse, Ecktürme, Laterne, Gold"],  # i18n: aus
	"wachturm": ["Steingeschoss, Wehrgang mit Zinnen", "Bergfried: Erker, Zinnenkranz, Spitzdach"],  # i18n: aus
	"steinturm": ["höher, Kragsteine, steiles Dach, Banner", "Bergfried: Ecktürmchen, Erker, Spitzhelm"],  # i18n: aus
	"bogenturm": ["zwei Lagen, verschlagener Fuß, Schilde", "Steinfuß, Schützengang, steiles Dach"],  # i18n: aus
	"huette": ["Fachwerkhaus mit Gaube", "Bürgerhaus: Steingeschoss, Zwerchgiebel"],  # i18n: aus
	"bauernkate": ["größere Kate, Gaube, Garten", "Bauernhof: Steingeschoss, Taubenschlag"],  # i18n: aus
	"reihenhaus": ["ein Geschoss höher, Erker", "Steinlauben, Treppengiebel, Banner"],  # i18n: aus
	"rundhaus": ["drittes Geschoss, weites Dach", "Wohnturm mit Treppenturm und Umgang"],  # i18n: aus
	"stadthaus": ["zweites Fachwerkgeschoss, Erker", "vier Geschosse, Schaugiebel, Eckerker"],  # i18n: aus
	"herrenhaus": ["ein Geschoss höher, Balkon, Gauben", "Schloss: Ecktürme, Mittelgiebel, Dachreiter"],  # i18n: aus
	"acker": ["höhere Mühle mit Galerie", "Steinmühle, großer Speicher, Fahne"],  # i18n: aus
	"pferch": ["Stall mit Heuboden, mehr Schafe", "Steinstall, Scherschuppen, Mauerpferch"],  # i18n: aus
	"schmiede": ["größere Esse, Schindelvordach", "Meisterschmiede mit Obergeschoss"],  # i18n: aus
	"schildmacherei": ["Obergeschoss, Schildreihe, Vordach", "Steingeschoss, Schauwand, Banner"],  # i18n: aus
	"goepel": ["Steinbrüstung, Dachlaterne, zwei Esel", "Steinpfeiler, Obergeschoss, Doppeldach"],  # i18n: aus
}


## Baut den Typ in der Ausbau-Stufe (ab 2) in den Baukasten und gibt die Stelle des Rauchs zurück (Vector3.ZERO =
## kein Rauch). Typen ohne Ausbau und Stufe 1 fängt gebaeude.gd vorher ab.
static func bauen(b: Kit, typ: String, stufe: int) -> Vector3:
	match typ:
		"dorfplatz":
			return Rathaus.rathaus(b, stufe)
		"wachturm":
			return Wehr.wachturm(b, stufe)
		"steinturm":
			return Wehr.steinturm(b, stufe)
		"bogenturm":
			return Wehr.bogenturm(b, stufe)
		"huette":
			return Wohnen.huette(b, stufe)
		"bauernkate":
			return Wohnen.bauernkate(b, stufe)
		"reihenhaus":
			return Wohnen.reihenhaus(b, stufe)
		"rundhaus":
			return Wohnen.rundhaus(b, stufe)
		"stadthaus":
			return Wohnen.stadthaus(b, stufe)
		"herrenhaus":
			return Wohnen.herrenhaus(b, stufe)
		"acker":
			return Arbeit.kornmuehle(b, stufe)
		"pferch":
			return Arbeit.schafstall(b, stufe)
		"schmiede":
			return Arbeit.schmiede(b, stufe)
		"schildmacherei":
			return Arbeit.schildmacherei(b, stufe)
		"goepel":
			return Arbeit.goepel(b, stufe)
	return Vector3.ZERO
