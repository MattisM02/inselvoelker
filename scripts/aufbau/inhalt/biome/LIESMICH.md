# Aufbau-Inhalt: Biome, Umwelt-Props und Effekte

Eigenständige Bibliothek für den neuen Aufbau (Dorf). Alles Low Poly aus Code, ein Material, Vertexfarben,
keine Bilder. Nichts hier hängt an der laufenden Aufbau-Szene; der Einbau geschieht von außen.

Maßstab: 1 Einheit ≈ 1 m, Ursprung jedes Props am Boden in der Mitte, Blick nach +Z.
Biom-Namen: `wiese`, `wald`, `fels`, `lehm`, `korn`, `heide`.

Kontaktbögen aller Varianten: `tools/aufbau_umgebung_bogen.tscn` (`-- --ordner=<Ordner>`).
Vorschau: `scenes/aufbau/demo_biome.tscn` (Tasten 1–6 Biom, 7 Katalog, 0 Übersicht, Leertaste Abbau anhalten).
Neues Beiwerk aus der Nähe: `werkzeug/beiwerk_bogen.tscn` (`-- --out=<Ordner> [--satz=…]`, Namen als Streifen unter dem Bild).
Test: `godot --headless --audio-driver Dummy --path . res://tests/aufbau_biome_inhalt_test.tscn`

## Teile

| Datei | Inhalt |
| --- | --- |
| `bi_farben.gd` | `BIOME`, Bodenfarbe je Biom (`BODEN_WIESE` … `BODEN_HEIDE`, `BODEN[biom]`), `PALETTE[biom]` (Grundton, heller, dunkler, Fleck), `ROHSTOFF[biom]` |
| `bi_props.gd` | `mesh(art, stufe, variante)` – jeder Prop als einzelnes Mesh, gecacht |
| `bi_boden.gd` | `hoehe(biom, x, z, startwert)`, `farbe(biom, x, z, startwert)` für eigenes Gelände; `flicken(biom, radius, startwert)` als fertiges Mesh |
| `bi_quelle.gd` | Node3D einer Rohstoffquelle mit Übergängen: `neu(art, variante)`, `treffer()`, `abbauen()`, `setze_stufe(s, animiert)`, `nachwachsen(dauer)`, Signal `stufe_geaendert` |
| `bi_flicken.gd` | fertiger Biom-Flicken: Boden, Quellen (`quellen`), Deko als MultiMesh, Belebung |
| `bi_saum.gd` | Saum zwischen zwei Biomen: `neu(a, b, linie, breite, startwert)` als fertiger Streifen (MultiMeshes), `wahl(a, b, t, rng)` für eigene Streuung, `RAND[biom]` |
| `bi_stimmung.gd` | Tageslicht warm gedämpft (Himmel, Umgebung, Sonne, Fülllicht) |
| `bi_mesh.gd`, `bi_wind.gdshader` | Mesh-Werkzeug und das gemeinsame Material; `BiMesh.setze_wind(stärke, richtung)` |
| `fx/*.tscn` | Effekte zum Anhängen an eine Stelle |

## Props

Rohstoffe mit drei Stufen (`VOLL` 0, `HALB` 1, `LEER` 2):

| Art | Biom | Varianten | voll → halb → leer |
| --- | --- | --- | --- |
| `tree` | wald | 0 Tanne, 1 Laubbaum, 2 Birke, 3 junge Tanne, 4 Kiefer, 5 Eiche, 6 schlanke Fichte, 7 goldgrüner Ahorn, 8 Pappel (Säule), 9 Weide (hängende Schleier, für feuchte Stellen), 10 Windflüchter (krumme Kiefer, für Fels und Heide), 11 Zwiesel-Buche (zwei Stämme) | Baum → Stumpf und liegender Stamm (längs +X) → Stumpf |
| `rock` | fels | 0 breite Gruppe mit rostwarmem Erz, 1 aufragende Platten mit dunklem Erz, 2 Felsnadeln (rostwarm), 3 Tafelfels aus gestuften Platten (dunkel) | Felsgruppe mit Adern → angebrochen mit Geröll → Geröllrest |
| `clay` | lehm | 0 groß, 1 kleiner | Lehmhügel → halbe Grube → leere Grube |
| `grain` | korn | 0, 1 | reifes Korn → halb gemäht mit Garbe → Stoppeln |
| `schaf` | heide | 0 dunkles Gesicht, 1 helles | volle Wolle → halb geschoren → geschoren |

Deko (nur Varianten): `busch` 8 (Laub, Wacholder, hell, Beeren, dürr, blühend, Hasel, Ginster), `blume` 8 (Margerite, Butterblume,
rosa Kelch, blaue Kerzen, Mohn, bunte Wiesenecke, Kornblumen mit Kamille, Schafgarbe), `stein` 8 (3 = bemooster Findling, 4 = geschichtete Platten,
5 = Stein im Gras, 6 = Kieselstreu, 7 = Spitzstein), `heidekraut` 5 (4 = hoher Heidebusch), `gras` 7 (kurz, trocken, Horst mit Rispen, Teppich, Horst mit Wiesenblumen, Windgras, Samenhalme),
`farn` 4 (3 = Farnnest), `pilz` 4 (braun, hell, rot mit Tupfen, Hexenring), `findling` 4 (2 = gespalten, 3 = Steinmann), `totholz` 3
(liegend, stehend, Reisighaufen), `jungbaum` 3 (Laub, Tanne, Birke), `stumpf` 3 (frisch, alt und bemoost, Stockausschlag),
`wurzel` 2 (Wurzelbögen, Wurzelteller mit gestürztem Stamm längs -X), `moos` 2 (Polster, Teppich), `geroell` 2 (Schuttfächer, Blockhalde), `scholle` 2 (Erdschollen, rissige Trockenplatten fürs Lehmland), `schilf` 3 (Schilf mit Kolben, Binsen, Schilfsaum längs X; für
Teichränder und feuchte Senken), `blumeninsel` 2 (bunt, gelb-weiß), `rain` 3 (Feldrain: Mohn und Kornblumen längs X,
Lesesteinhaufen, Disteln), `stamm`, `garbe`, `holzstapel`, `schlot` (kleiner Brennofen, Rauch an
`BiProps.schlot_muendung()`), `saat` 3 (wachsendes Korn: Keimling, grün, fast reif).

Alle Meshes tragen `BiMesh.material()` und taugen für MultiMesh. Wind steckt im Material (UV.x = Auslenkung),
auch im MultiMesh. Höchstens 1.500 Flächen je Mesh.

**Wo die Flächen sitzen.** Laubbäume tragen 500 bis 670 Flächen (gestaffelte Ballen mit Laubpolstern, gewachsener
Stamm mit Wurzelanlauf), die Tanne nur gut 200, weil sie zu Tausenden steht, Erzfelsen etwa 550. Für Kulissen weit
hinter dem Spielfeld gibt es `BiProps.fern("tree", variante)`: gleicher Umriss, gleiche Farben, 70 bis 100 Flächen.
Messen: `godot --headless -s res://tools/aufbau_props_mass.gd`; Bilder: `tools/aufbau_grafik2_bogen.tscn` (Props
nah) und `tools/aufbau_grafik2_shots.tscn` (Welt, mit Dreiecksbilanz je MultiMesh).

## Saum zwischen Biomen

`bi_saum.gd` löst die harte Kante zwischen zwei Biomen auf: Farn und Jungbäume laufen aus dem Wald in die Wiese aus,
Geröll rollt vom Fels ins Gras, am Korn steht der Feldrain. Nur Deko, keine Quellen.

```gdscript
const BiSaum = preload("res://scripts/aufbau/inhalt/biome/bi_saum.gd")
add_child(BiSaum.neu("wald", "wiese", PackedVector3Array([von, knick, nach]), 3.0, 7))   # a links der Linie, b rechts
var w := BiSaum.wahl("fels", "heide", t, rng)   # t: -1 tief in a … 0 Kante … +1 tief in b; [] oder [Art, Variante, Größe]
```

Vorschau: `scenes/aufbau/demo_saum.tscn` (Tasten 1–6 Paar, Leertaste Saum an/aus; `-- --shots=<Ordner>` schreibt je Paar
ein Bild „harte Kante / mit Saum“). Last: etwa 4 bis 5 Teile je laufendem Meter Kante, je Art und Variante ein
MultiMesh ohne Schattenwurf.

## Effekte (`fx/`)

| Szene | Wirkung | wichtige Werte |
| --- | --- | --- |
| `fx_staub.tscn` | Staubwolke, einmalig, räumt sich weg | `farbe`, `menge`, `groesse` |
| `fx_splitter.tscn` | fliegende Brocken, einmalig | `farbe`, `menge`, `groesse` |
| `fx_rauch.tscn` | Rauch aus dem Schornstein | `staerke`, `an` |
| `fx_blaetter.tscn` | fallende Blätter (dauerhaft oder `einmalig`) | `radius`, `hoehe`, `menge` |
| `fx_voegel.tscn` | Vögel kreisen | `anzahl`, `radius`, `hoehe`, `tempo` |
| `fx_insekten.tscn` | Schmetterlinge am Boden | `anzahl`, `radius` |
| `fx_wind.tscn` | Böen (steuert das Material) und Flugsamen | `staerke`, `boeen`, `richtung`, `samen` |

Werte vor `add_child` setzen. Alles CPUParticles3D bzw. MultiMesh: läuft gleich auf Desktop und im Web.

## Beispiel

```gdscript
const BiProps = preload("res://scripts/aufbau/inhalt/biome/bi_props.gd")
const BiQuelle = preload("res://scripts/aufbau/inhalt/biome/bi_quelle.gd")
const BiFarben = preload("res://scripts/aufbau/inhalt/biome/bi_farben.gd")

var baum = BiQuelle.neu("tree", 1)          # Laubbaum, voll
add_child(baum)
baum.treffer()                              # Axtschlag
baum.abbauen()                              # fällt um, Stumpf und Stamm bleiben
var stoppeln: ArrayMesh = BiProps.mesh("grain", BiProps.LEER)
var boden: Color = BiFarben.BODEN_HEIDE
```
