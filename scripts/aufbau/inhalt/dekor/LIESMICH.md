# Aufbau-Inhalt: Dekor-Bibliothek

Low-Poly-Dekor aus dem Code für den neuen Aufbau (docs/aufbau_neu.md): Wege und Plätze, Zäune und Mauern, Vorräte,
Markt, Licht, Stimmung. Eigenständig: nichts im Spiel benutzt sie bisher, der Aufbau bindet sie über `dekor.gd` ein.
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

## Typen

| Gruppe | Typen |
| --- | --- |
| `wege` | `pfad_gerade`, `_kurve`, `_abzweig`, `_kreuzung`, `_ende` (Trampelpfad) · `pflaster_…` (dieselben fünf) · `marktpflaster` · `marktmitte` · `graben` (trocken, entlang Z) · `bruecke` (6 lang entlang X) |
| `zaun` | `holzzaun` · `zauntor` · `flechtzaun` und `lesesteine` (Feldgrenzen) · `steinmauer` · `mauerpfeiler` · `mauertor` |
| `lager` | `heuhaufen` · `holzstapel` · `faesser` · `kisten` · `sackstapel` · `lager_<ware>_<1–3>` (15 Füllungen) |
| `markt` | `marktstand` · `marktstand_tuch` · `verkaufstisch_korn`, `_wolle`, `_ton`, `_erz` · `banner` · `fahne` · `wimpel` · `wimpelkette` · `brunnen` (trocken, abgedeckt) · `bank` · `pflanzkuebel` · `wegweiser` (drei Arme) · `wegweiser_<biom>` (ein Arm nach +X, Symbol statt Text) |
| `licht` | `fackel` · `laterne` · `lagerfeuer` |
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
- `demo_dekor.gd` + `scenes/aufbau/demo_dekor.tscn` – Demo, Tasten 1–8: Wege, Zäune, Vorräte, Markt, Stimmung,
  Licht, Dorfecke bei Tag und am Abend.
- Test: `godot --headless --audio-driver Dummy --path . res://tests/aufbau_dekor_test.tscn`
  (noch nicht in der CI-Reihe „aufbau“ – der Eintrag in `.github/workflows/tests.yml` fehlt absichtlich, weil diese
  Bibliothek keine bestehende Datei ändert).
- Vorschaubilder: `… --screen 1 --resolution 1600x900 res://scenes/aufbau/demo_dekor.tscn -- --shots=<ordner>`
  (Stand: `entwuerfe/aufbau_neu/dekor/`, nicht im Repo).
