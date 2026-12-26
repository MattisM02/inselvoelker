# Aufbau-Inhalt: Dekor-Bibliothek

Low-Poly-Dekor aus dem Code für den neuen Aufbau (docs/aufbau_neu.md): Wege und Plätze, Zäune und Mauern, Vorräte,
Markt, Licht, Stimmung, Bodenplatten. Eigenständig: nichts im Spiel benutzt sie bisher, der Aufbau bindet sie über `dekor.gd` ein.
Sie nutzt den Baukasten, den Stil je Volk und das Material der Gebäude (`../gebaeude/`), ändert dort aber nichts.

- Maßstab wie bei den Gebäuden: 1 Einheit = etwa 1 m, Ursprung am Boden in der Mitte, Blick nach +Z.
- Farben an den Ecken, eine Fläche je Mesh, **dasselbe eine Material wie die Gebäude** (MultiMesh-tauglich).
- Keine Texturen, keine Konturen, kein Wasser, keine Higgsfield-Credits.
- Jedes Teil sieht bei jedem Start gleich aus (fester Zufall je Typ).

## Schnittstelle

```gdscript
const Dekor = preload("res://scripts/aufbau/inhalt/dekor/dekor.gd")

var mesh := Dekor.dekor_mesh("marktstand", volksfarbe)   # je Typ und Farbe einmal gebaut; Dekor.mesh() ist dasselbe
var mat := Dekor.material()                              # das Material der Gebäude
var abend := Dekor.material_abend()                      # gleiches Aussehen, Flammen und Laternenglas leuchten
abend.set_shader_parameter("abend", 1.0)                 # 0 Tag, 1 Nacht – ein Material für alle Teile
var l := Dekor.licht("laterne")                          # {} oder {pos, farbe, energie, weite} für ein OmniLight3D
var r := Dekor.radius("brunnen")                         # Platzbedarf am Boden
var lang := Dekor.laenge("holzzaun")                     # 4: Abschnitt entlang X bzw. Kante der Kachel; 0 = Einzelteil
```

Die Volksfarbe färbt Tuch, Bänder, Wimpel, Blumen und Dachkappen; Banner, Mauertor und Marktplatz-Mitte zeigen dazu
das Symbol des Volks (Kreis, Dreieck, Raute, Quadrat). Ohne Farbe gilt `Dekor.NEUTRAL`.

**Wege legen.** Jeder Weg ist eine Kachel von 4 × 4, Anschluss in der Mitte der Kanten. `weg_kachel` wählt aus den
Anschlüssen der vier Nachbarn das Stück und seine Drehung:

```gdscript
var k := Dekor.weg_kachel("pflaster", west, sued, ost, nord)   # west = −X, sued = +Z, ost = +X, nord = −Z
knoten.mesh = Dekor.dekor_mesh(k.typ)
knoten.rotation.y = k.dreh
```

**Lager füllen.** `Dekor.lager_typ("holz", anteil)` gibt je Rohstoff (`holz`, `lehm`, `getreide`, `wolle`, `erz`) und
Füllstand 0 bis 1 den Typ der sichtbaren Füllung zurück (`lager_holz_1` … `_3`), bei leerem Lager `""`.

**Landschaft schmücken.** `Dekor.fuer_biom("korn")` nennt das Beiwerk, das zu einer Landschaft passt
(`wiese`, `wald`, `fels`, `lehm`, `korn`, `heide`); der erste Eintrag ist das lose Beiwerk `deko_<biom>`.

**Abschnitte reihen.** Zäune, Mauern, Tore und die Wimpelkette sind 4 lang entlang X und enden bündig an ±2 –
gleiche Länge wie die Palisade der Gebäude. Der Mauerpfeiler (0,8) sitzt an Ecken und Enden.

**Kategorie und Stufe (Kontrakt mit dem Kern).** Jedes neuere Teil trägt in `Dekor.ARTEN[typ]` die Felder `name`,
`kategorie` (`"deko"`, `"platte"`, `"platte_mauer"`), `r` (Radius am Boden) und `stufe` (1–5: ab welcher
Rathaus-Stufe es freigeschaltet ist). `Dekor.kategorie(typ)` und `Dekor.stufe(typ)` lesen sie (ältere Teile: `deko`,
Stufe 1), `Dekor.typen_kategorie("platte", rathaus_stufe)` listet, was schon gebaut werden darf.

## Bodenplatten: Raster und Anker

Bodenplatten sind eine **flache Schicht** (Oberkante höchstens 0,15) unter Gebäuden und Dekor, Ursprung Boden-Mitte.

- **Rastermaß:** `Dekor.RASTER` = 4. Eine Platte ist eine Kachel von 4 × 4 mit Kanten bei ±2 – dieselbe Kachel wie
  die Wege. Anschluss-Streifen nutzen die Teiler 2 und 1: 4 × 2, 4 × 1, Eckplatte 2 × 2. `Dekor.mass(typ)` nennt die
  Grundfläche (X, Z), `Dekor.raster_punkt(typ, punkt)` die nächste Stelle im Raster. Jedes Mesh füllt seine
  Grundfläche genau, Platten liegen also lückenlos aneinander.
- **Kanten einer Platte:** `Dekor.kanten(typ)` gibt vier Einträge in der Reihenfolge der Wege `[−X, +Z, +X, −Z]`:
  `{mitte, n, lang, dreh}` – Mitte der Kante im Bezug des Teils, Normale nach außen, Länge, und die `rotation.y`
  einer Mauer, die auf dieser Kante steht.
- **Mauer rastet an Platte (magnetisch):** Eine Mauer ist 4 lang und läuft entlang ihrer X-Achse. Sie rastet mit
  ihrer **Mittellinie auf die Kante**, Mauer-Mitte = Kanten-Mitte:
  `Dekor.mauer_an_platte(typ, platte_pos, platte_dreh, zeiger)` → `{pos, dreh, abstand, kante}` für die Kante, die
  dem Zeiger am nächsten liegt (alles in Welt-X/Z, `dreh` = `rotation.y`).
- **Platte dockt an Mauer:** `Dekor.platte_an_mauer(typ, mauer_pos, mauer_dreh, seite, versatz)` → `{pos, dreh}`.
  `seite` +1 / −1 wählt die Mauerseite, `versatz` schiebt von der Mittellinie weg (z. B. halbe Mauerdicke). Das geht
  in allen acht Mauer-Richtungen. Der Anker ist `Dekor.mauer_anker(typ)`, die Stelle der Mauer-Mitte im Bezug des
  Teils: bei `platte_mauer` das Feld `mauer` – `(0, 0)` = Teil liegt mittig unter der Mauer (Mauersockel, Eckplatte),
  `(0, −Tiefe/2)` = die Kante −Z liegt auf der Mittellinie, das Teil liegt auf der Seite +Z (Wehrgang, Bohlengang,
  Bordkante). Ganze Platten docken ebenso mit ihrer Kante −Z an.
- Ein Wehrgang (4 × 2) an der Mauer und eine ganze Platte davor (`versatz` 2) schließen bündig an; die Eckplatte
  (2 × 2) liegt unter Pfeilern und deckt die Stöße der Streifen an Ecken.

## Typen

| Gruppe | Typen |
| --- | --- |
| `wege` | `pfad_gerade`, `_kurve`, `_abzweig`, `_kreuzung`, `_ende` (Trampelpfad) · `pflaster_…` (dieselben fünf) · `marktpflaster` · `marktmitte` · `graben` (trocken, entlang Z) · `bruecke` (6 lang entlang X) |
| `zaun` | `holzzaun` · `zauntor` · `flechtzaun` und `lesesteine` (Feldgrenzen) · `steinmauer` · `mauerpfeiler` · `mauertor` |
| `lager` | `heuhaufen` · `holzstapel` · `faesser` · `kisten` · `sackstapel` · `lager_<ware>_<1–3>` (15 Füllungen) |
| `markt` | `marktstand` · `marktstand_tuch` · `verkaufstisch_korn`, `_wolle`, `_ton`, `_erz` · `banner` · `fahne` · `wimpel` · `wimpelkette` · `brunnen` (trocken, abgedeckt) · `bank` · `pflanzkuebel` · `wegweiser` (drei Arme) · `wegweiser_<biom>` (ein Arm nach +X, Symbol statt Text) |
| `licht` | `fackel` · `laterne` · `lagerfeuer` |
| `platten` (Kategorie `platte`, 4 × 4) | Stufe 1: `platte_kopfstein` · `platte_dielen` · `platte_kies` · `platte_sand` · `platte_rasen` · `platte_rasenkante` (Steinkante an −Z) · `platte_trittsteine` (von −X nach +X) · Stufe 2: `platte_ziegel` · `platte_naturstein` · `platte_terrakotta` · Stufe 3: `platte_fliesen` · Stufe 4: `platte_marmor` · Stufe 5: `platte_mosaik` (Symbol des Volks) |
| `platten` (Kategorie `platte_mauer`) | `mauer_bordkante` (4 × 1, Stufe 1) · `mauer_bohlengang` (4 × 2, Stufe 2) · `mauer_wehrgang` (4 × 2, Stufe 3) – Mauer auf der Kante −Z · `mauer_sockel` (4 × 2, Stufe 2) · `mauer_eckplatte` (2 × 2, Stufe 2) – mittig unter Mauer bzw. Pfeiler |
| `garten` (Kategorie `deko`) | Stufe 1: `hecke` und `waescheleine` (4 lang) · `obstbaum` · `rosenbeet` · `blumentreppe` · `heuballen` · `handkarren` (Blick nach +X) · `fassstapel` · `vogelhaus` · `grenzstein` · Stufe 2: `heckenbogen` (4 lang, Durchgang 1,4) · `spalier` (2 lang) · `zierbaum` · `sonnensegel` · `steinbank` · `feuerschale` (Licht) · Stufe 3: `pergola` |
| `prunk` (Kategorie `deko`) | Stufe 2: `girlande` (4 lang) · `festbaum` · Stufe 3: `festlaeufer` und `fahnenreihe` (4 lang) · `prunkfahne` · `wappenschild` · `sonnenuhr` · `ziersaeule` · `glockenstuhl` · `denkmalsockel` · Stufe 4: `kandelaber` (Licht) · `blumenschale` · `standbild` · Stufe 5: `denkmal` · `ehrenbogen` (4 lang, Durchgang 2,3) |
| `stimmung` | `blumenbeet` · `laubhaufen` · `vogelscheuche` · `hackklotz` · `schubkarre` (Blick nach +X) · `bienenstand` · `steinmann` · `futterraufe` · `kuerbisbeet` · `deko_<biom>` (sechs Landschaften) |

`Dekor.typen(gruppe)` listet sie auf, `Dekor.ARTEN[typ]` trägt Name, Radius, Gruppe und Länge.

## Hinweise für den Einbau

- Wege liegen 4 bis 11 cm über null. Auf welligem Gelände die Kachel auf die Bodenhöhe ihrer Mitte setzen; bei
  starkem Gefälle lieber den Boden unter Wegen einebnen.
- Der Graben ist eine flache Attrappe für ebenes Gelände (dunkle Sohle zwischen zwei Wällen). Wer das Gelände
  wirklich absenkt, braucht nur die Brücke.
- Lichter: `Dekor.licht(typ)` liefert nur den Punkt. Wie viele OmniLights abends wirklich brennen, entscheidet der
  Aufbau (Demo: 9 ohne Schatten). Das Leuchten von Flamme und Glas kostet nichts, es steckt im Abend-Material.
- Dreiecke je Teil: 12 bis etwa 1.100 (volle Lager-Füllung Holz), die meisten unter 400.

## Dateien

- `dekor.gd` – Schnittstelle, Typen, Lichtpunkte, Wegstücke, Abend-Material.
- `d_kit.gd` – Baukasten (erbt `../gebaeude/g_kit.gd`): fester Zufall, Glut, Symbol, Blume, Gras, Balken.
- `d_wege.gd`, `d_zaun.gd`, `d_markt.gd`, `d_stimmung.gd` – die Teile.
- `d_garten.gd` – Garten, Hof und Markt (17 Teile).
- `d_prunk.gd` – Prunk und Fest (15 Teile).
- `d_platten.gd` – Bodenplatten und Mauer-Anschluss-Teile, Raster und Anker. Neuere Bibliotheken bringen ihre
  Einträge selbst mit (`arten()`) und bauen über `bau(b, typ)`; `dekor.gd` trägt sie in `_static_init` ein.
- `demo_dekor.gd` + `scenes/aufbau/demo_dekor.tscn` – Demo, Tasten 1–9 und 0: Wege, Zäune, Vorräte, Markt, Stimmung,
  Licht, Dorfecke bei Tag und am Abend, Bodenplatten, Platz mit Mauer, Garten, Garten hinter der Hecke, Prunk, Festplatz am Abend.
- Test: `godot --headless --audio-driver Dummy --path . res://tests/aufbau_dekor_test.tscn` (läuft in der CI-Reihe
  „aufbau“).
- Vorschaubilder: `… --screen 1 --resolution 1600x900 res://scenes/aufbau/demo_dekor.tscn -- --shots=<ordner>`
  (Stand: `entwuerfe/aufbau_neu/dekor/`, nicht im Repo).
