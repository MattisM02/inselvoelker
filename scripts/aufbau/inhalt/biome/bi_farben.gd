extends RefCounted
## Aufbau-Inhalt, Biome: Namen und Bodenfarben.
## Eine Grundfarbe je Biom als benannte Konstante, dazu eine kleine Palette für die Facetten des Bodens.
## Die Töne folgen docs/stil.md (Wald, Hügel/Lehm, Weide, Acker, Gebirge); die Heide ist neu.

const WIESE := "wiese"
const WALD := "wald"
const FELS := "fels"
const LEHM := "lehm"
const KORN := "korn"
const HEIDE := "heide"

## Reihenfolge wie im Auftrag: Bauland, Holz, Erz/Stein, Lehm, Getreide, Wolle.
const BIOME: Array = [WIESE, WALD, FELS, LEHM, KORN, HEIDE]

## Grundfarbe des Bodens je Biom.
const BODEN_WIESE := Color("#90a967")
const BODEN_WALD := Color("#4c6538")
const BODEN_FELS := Color("#908f8a")
const BODEN_LEHM := Color("#ad6d57")
const BODEN_KORN := Color("#edce83")
const BODEN_HEIDE := Color("#8d7d5c")

const BODEN := {
	WIESE: BODEN_WIESE,
	WALD: BODEN_WALD,
	FELS: BODEN_FELS,
	LEHM: BODEN_LEHM,
	KORN: BODEN_KORN,
	HEIDE: BODEN_HEIDE,
}

## Palette je Biom: [Grundton, heller, dunkler, Fleck]. Der Fleck ist das Zweitmerkmal des Bodens
## (Blumentupfer, Nadelstreu, Erzband, Lehmriss, Furche, Heidekraut).
const PALETTE := {
	WIESE: [Color("#90a967"), Color("#9cb473"), Color("#84a05e"), Color("#b3bf7c")],
	WALD: [Color("#4c6538"), Color("#587241"), Color("#425a32"), Color("#6b5a3c")],
	FELS: [Color("#908f8a"), Color("#9b9a95"), Color("#7f7e7a"), Color("#9a7f6e")],
	LEHM: [Color("#ad6d57"), Color("#ba7a62"), Color("#9a5e4b"), Color("#84503f")],
	KORN: [Color("#edce83"), Color("#f2d792"), Color("#dfbd6f"), Color("#c9a65e")],
	HEIDE: [Color("#8d7d5c"), Color("#9a8a68"), Color("#7d6e50"), Color("#8f7a86")],
}

## Welcher Rohstoff-Prop zu welchem Biom gehört ("" = Bauland ohne Rohstoff).
const ROHSTOFF := {
	WIESE: "",
	WALD: "tree",
	FELS: "rock",
	LEHM: "clay",
	KORN: "grain",
	HEIDE: "schaf",
}

## Neutraler Weg-/Erdton zwischen den Flicken (Demo-Untergrund).
const ERDE := Color("#b9a67f")


static func boden(biom: String) -> Color:
	return BODEN.get(biom, BODEN_WIESE)


static func palette(biom: String) -> Array:
	return PALETTE.get(biom, PALETTE[WIESE])
