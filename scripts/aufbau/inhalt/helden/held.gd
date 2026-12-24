extends RefCounted
## Anführer je Volk: Mesh, Staerke als reine Datenwerte, neutraler Titel. KEINE Spiellogik: der Kern liest
## `staerke(volk)` und verdrahtet sie selbst. Siehe LIESMICH.md.

const HeldNetz = preload("res://scripts/aufbau/inhalt/helden/held_netz.gd")
const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")

const VOELKER: Array = ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"]

## Der Held steht etwas über den Insulanern (Wächter 1,8 m mit Hut). Mesh bleibt unverändert; wer ihn größer
## zeichnen will, skaliert die Instanz um GROESSE (siehe `transform()`).
## Schrittlänge: `P.SCHRITT[nr] * GROESSE`, dann rutschen die Füße nicht.
const GROESSE := 1.12

## Volksform wie bei den Figuren (circle, triangle, diamond, square).
const FORM := {"bergvolk": "triangle", "handelsliga": "circle", "waldlaeufer": "diamond", "seefahrerbund": "square"}

## Tätigkeiten, die der Held beherrscht (Namen wie in fig_posen.gd): alle Nummern der Figuren-Bibliothek
## laufen, die Wächter-Tätigkeiten sind auf seine Stabwaffe und seinen Schild abgestimmt.
const TAETIGKEITEN := {
	"warten": P.WARTEN, "gehen": P.GEHEN, "laufen": P.LAUFEN, "wache": P.WACHE, "marsch": P.MARSCH,
	"waffe_tragen": P.WAFFE_TRAGEN, "ueben": P.UEBEN, "angriff": P.ANGRIFF, "block": P.BLOCK,
	"jubeln": P.JUBELN, "winken": P.WINKEN, "umsehen": P.UMSEHEN,
}

## Stärken. Jeder Eintrag: art (Kennung für den Kern), wert (Anteil, 0,25 = 25 %), radius (m um den Helden, in
## dem die Wirkung gilt; 0 = nur der Held selbst), ziel (wen oder was es betrifft), text (Spielertext).
## Alle Werte sind bewusst klein: ein Held ist eine Hilfe, kein Sieg auf Knopfdruck.
const STAERKEN := {
	"bergvolk": {
		"art": "panzerung", "wert": 0.25, "radius": 6.0, "ziel": "waechter_im_umkreis",
		"text": "Zäher Verteidiger: Der Held und alle Wächter in der Nähe nehmen ein Viertel weniger Schaden.",  # i18n: aus
	},
	"handelsliga": {
		"art": "baukosten", "wert": 0.15, "radius": 12.0, "ziel": "bauplaetze_im_umkreis",
		"text": "Marktmeister: Bauten in seiner Nähe kosten ein Siebtel weniger Rohstoffe.",  # i18n: aus
	},
	"waldlaeufer": {
		"art": "tempo_sicht", "wert": 0.2, "radius": 0.0, "ziel": "held", "sicht": 0.3,
		"text": "Pfadmeister: Der Held ist ein Fünftel schneller und sieht ein Drittel weiter.",  # i18n: aus
	},
	"seefahrerbund": {
		"art": "ansturm", "wert": 0.2, "radius": 5.0, "ziel": "waechter_im_umkreis",
		"text": "Fahrtenführer: Der Held und alle Wächter in der Nähe schlagen ein Fünftel härter zu.",  # i18n: aus
	},
}

const TITEL := {
	"bergvolk": "Schildwart",  # i18n: aus
	"handelsliga": "Marktmeister",  # i18n: aus
	"waldlaeufer": "Pfadmeister",  # i18n: aus
	"seefahrerbund": "Fahrtenführer",  # i18n: aus
}


## Das Helden-Mesh. farbe = Volksfarbe (Schnittfarbe), nur ein Material für alle Helden: `material()`.
static func mesh(volk: String, farbe: Color) -> ArrayMesh:
	match volk:
		"bergvolk":
			return HeldNetz.bergvolk(farbe)
		"handelsliga":
			return HeldNetz.handelsliga(farbe)
		"waldlaeufer":
			return HeldNetz.waldlaeufer(farbe)
		"seefahrerbund":
			return HeldNetz.seefahrerbund(farbe)
	push_warning("Held.mesh: unbekanntes Volk '%s'" % volk)
	return HeldNetz.bergvolk(farbe)


## Dasselbe Material wie für die Menschen der Figuren-Bibliothek (gleicher Shader, gleiche Posen-Textur).
static func material() -> ShaderMaterial:
	return FigRig.material(P.rig())


## {art, wert, radius, ziel, text} (bei waldlaeufer zusätzlich sicht). Eine Kopie: der Aufrufer darf sie ändern.
static func staerke(volk: String) -> Dictionary:
	return (STAERKEN.get(volk, {}) as Dictionary).duplicate(true)


## Neutraler Titel statt eines Namens (Vorschlag, gehört nicht zu einer Marke).
static func name_vorschlag(volk: String) -> String:
	return str(TITEL.get(volk, "Anführer"))  # i18n: aus


static func form(volk: String) -> String:
	return str(FORM.get(volk, "square"))


## Instanz-Transform: Held am Ort, mit gier gedreht, um GROESSE vergrößert.
static func transform(ort: Vector3, gier: float) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(0, gier, 0)).scaled(Vector3.ONE * GROESSE), ort)
