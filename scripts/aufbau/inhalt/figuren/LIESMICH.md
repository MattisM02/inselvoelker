# Figuren-Bibliothek für den Aufbau

Insulaner, Wächter, Schafe und Vögel aus dem Code: Low Poly, flache Flächen, Farbe je Ecke, keine Texturen, keine
Konturen. Eigenständig; hängt an keiner Spiel-Datei und ändert keine.

| Datei | Inhalt |
| --- | --- |
| `fig_rig.gd` | Gerüst, gebackene Posen-Textur, der eine Shader, `material(rig)` |
| `fig_posen.gd` | Gelenke und Tätigkeiten der Menschen, Nummern, Tempo, Schrittlängen, Ereignisse, Treffpunkte |
| `fig_arbeit.gd` | Abbau und Arbeit (Axt, Hacke, Spaten, Sichel, Schere, Hammer, Tragen) aus Werkzeugbahn und Standfüßen |
| `fig_gang.gd` | Gang, Laufen, Marsch, Säen, Ruhe, Feierabend, Jubel und Kampf mit demselben Löser (Füße, die stehen bleiben) |
| `fig_tiere.gd` | dasselbe für Schaf und Vogel |
| `fig_netz.gd` | Meshes: `insulaner`, `waechter`, `truppe`, `last`, `schaf`, `vogel` |
| `fig_truppen.gd` | Truppen (Fassung 3): Bogenschütze, Speerträger, Späher; passende Tätigkeiten, Pfeil |
| `fig_schar.gd` | Schau-Variante: verwaltet und zeichnet beliebig viele Figuren |
| `fig_heide.gd` | Herde und Vögel, die von selbst leben |
| `demo_figuren.gd`, `scenes/aufbau/demo_figuren.tscn` | Vorschau |
| `demo_truppen.gd`, `scenes/aufbau/demo_truppen.tscn` | Vorschau der Truppen: Fenster, Standbilder, Film |
| `abbau_schau.gd` | Schau der Arbeits-Bewegungen mit Rohstoff: Standbilder und Film |
| `figuren_bogen.gd` | Kontaktbögen (Völker, Nah, Vielfalt, jede Tätigkeit in sechs Phasen) und Film der Hauptbewegungen |
| `figuren_test.gd` | Test |

## Maße

1 Einheit = 1 m. Insulaner mit Hut etwa 1,8 hoch (ohne Hut 1,5), Schaf 0,95 hoch und 1,2 lang, Vogel 0,3 lang.
Ursprung am Boden in der Mitte, Blick nach +Z. Kein Skalieren nötig.

## Variante b: eigenes MultiMesh (für den Aufbau)

Je Volk ein Mesh, ein Material für alle, Bewegung im Vertex-Shader.

```gdscript
const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const FigNetz = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")

var mm := MultiMesh.new()
mm.transform_format = MultiMesh.TRANSFORM_3D
mm.use_custom_data = true
mm.mesh = FigNetz.insulaner(farbe, form)      # form: circle, triangle, diamond, square (KtArt.PEOPLE)
mm.instance_count = 160
var mi := MultiMeshInstance3D.new()
mi.multimesh = mm
mi.material_override = FigRig.material(P.rig())
# je Bild und Figur:
mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, gier, 0)), ort))
mm.set_instance_custom_data(i, Color(takt, P.AXT, keim, 0.0))
```

`INSTANCE_CUSTOM`:

| Kanal | Bedeutung |
| --- | --- |
| x | Takt: Phase im Bogenmaß, ein Durchlauf = TAU. Bitte auf 0..TAU begrenzen (`fposmod`). |
| y | Tätigkeit als Zahl (Tabelle unten) |
| z | Keim 0..1: Farbunterschiede (Haut, Haar, Stoff), Körperbau, Frisur und Bart. 0 = Grundform und Grundfarben. |
| w | Überblenden: alte Tätigkeit + ihr Anteil 0..0,99. 0 = hart umschalten. |

Das Werkzeug steckt im Mesh und erscheint von selbst mit der passenden Tätigkeit. Der Wächter
(`FigNetz.waechter(farbe, form)`) trägt Speer und Schild immer.

### Tracht je Volk

Jedes Volk hat eigene Kleidung, nicht nur eine andere Hutfarbe (Fassung 2; seit Fassung 3 feiner, höchstens 2100 Dreiecke je Mesh, Truppen höchstens 2300):

| Form | Volk | Insulaner | Wächter |
| --- | --- | --- | --- |
| circle | Handelsliga | Krempenhut mit Feder, Schärpe, Geldbeutel, Halskrause | Eisenhut mit Krempe |
| triangle | Bergvolk | Gugel mit Schulterkragen, Lederschurz, kräftiger | spitzer Nasalhelm |
| diamond | Waldläufer | moosgrüner Kittel, Umhang, Kapuze im Nacken, Messer | Lederkappe mit Blatt |
| square | Seefahrerbund | Streifenhemd, Halstuch, gekrempelte Hose, flache Mütze | flacher Topfhelm |

Der Wächter trägt einen Waffenrock in der Volksfarbe; die Form des Volks steht auf Brust und Schild. `"kleid"`
gibt Kleid mit Mieder, Schürze und Kopftuch (Zopf oder Knoten). Aus dem Keim wählt der Shader Körperbau (Bauch,
Brust), eine von vier Frisuren und einen von vier Bärten: Teile mit `UV2.y` = Gruppe (1 Bauch, 2 Brust, 10..13
Frisur, 20..23 Bart), nicht gewählte fallen auf ihr Gelenk zusammen. Beim Bauen setzt `FigNetz.gruppe` die Gruppe
der folgenden `teil()`-Aufrufe. Helden und Räuber nutzen weiter die alten Bausteine (`_beine`, `_arme`, `_kopf`).

### Tätigkeiten der Menschen

| Nr. | Name | Zeigt | Tempo (rad/s) | Weg je Durchlauf |
| --- | --- | --- | --- | --- |
| 0 | warten | steht, atmet, Gewicht auf einem Bein | 1,6 | |
| 1 | gehen | Ferse, Abrollen, Gewicht wandert, Arme schwingen gegen | 8,6 | 1,26 |
| 2 | axt | Holzen: über die Schulter ausholen, Schlag in den Stamm, die Axt steckt, freihebeln | 3,3 | |
| 3 | tragen | Kiepe auf dem Rücken, schwer, vorgebeugt, schwankend | 6,0 | 0,74 |
| 4 | hacke | Stein und Erz: Spitzhacke hoch, Einschlag, Abprall, Zwischenatmer | 2,85 | |
| 5 | spaten | Lehm: einstechen, mit dem Fuß nachtreten, ausheben, zur Seite werfen | 2,17 | |
| 6 | sichel | Ernten: Halme fassen, tiefer Schnitt, Bündel ablegen | 3,7 | |
| 7 | schere | Schafe scheren: kniend, drei Züge mit Schnippeln, Vlies abnehmen | 1,96 | |
| 8 | hammer | Bauen: fester Schlag, leichterer Schlag, nachfassen | 3,93 | |
| 9 | wache | Wächter: Speer bei Fuß | 1,2 | |
| 10 | marsch | Wächter: Gleichschritt, stampfend | 7,4 | 1,2 |
| 11 | ueben | Wächter: zwei Stöße und Deckung | 4,4 | |
| 12 | saeen | Säen im Gehen, Saatbeutel, Wurf aus der Hand | 4,2 | 0,86 |
| 13 | jubeln | zwei Hüpfer mit Ausholen und Landung, Arme hoch | 7,0 | |
| 14 | umsehen | Ruhe: Hand über die Augen, Blick wandert | 1,3 | |
| 15 | strecken | Ruhe: auf die Zehen, Arme hoch | 1,5 | |
| 16 | stirn | Ruhe: Stirn wischen, andere Hand in der Hüfte | 1,7 | |
| 17 | sitzen | Ausruhen am Boden | 1,0 | |
| 18 | laufen | mit Flugphase | 12,0 | 2,1 |
| 19 | waffe_tragen | Wächter: locker unterwegs | 7,6 | 1,2 |
| 20 | angriff | Wächter: ausholen, Ausfallschritt, Stoß, zurück | 5,0 | |
| 21 | block | Wächter: Schild hoch, Stoß abfangen | 2,4 | |
| 22 | winken | (Tempo seit Fassung 2: 2,1, vorher 6,0) | 2,1 | |
| 23 | reden | Ruhe: im Gespräch, Hände erzählen | 2,0 | |
| 24 | feierabend | Hände in die Hüften, durchstrecken | 1,4 | |
| 25 | bogen | Bogenschütze: Pfeil ziehen, auflegen, heben und ausziehen, halten, lösen | 2,4 | |
| 26 | spaehen | Späher: rechtes Knie am Boden, Hand über den Augen, Blick wandert | 1,1 | |
| 27 | horn | Späher: Horn an den Mund, Kopf in den Nacken, blasen | 1,8 | |

Die Nummern 0 bis 11 sind abgestimmt und fest (der Test prüft sie); neue kommen hinten an. Als Konstanten:
`P.WARTEN`, `P.GEHEN`, … Tempo und Weg stehen in `P.TEMPO` und `P.SCHRITT`.

- Arbeit und Ruhe: `takt += P.TEMPO[nr] * delta`.
- Gehen und Tragen: `takt += strecke / P.SCHRITT[nr] * TAU`, dann rutschen die Füße nicht.
- Jede Pose steht mit der tiefsten Sohle genau auf dem Boden.
- `P.RUHE` (Folge der Ruhe-Varianten) enthält jetzt auch `reden`; `P.nummer(name)` gibt die Nummer zu einem Namen.
- Ruhe- und Kampfbewegungen mischen mit `INSTANCE_CUSTOM.w` weich ineinander wie bisher.

### Abbau und Arbeit: Aufprall, Ereignisse, Treffpunkt

Die sieben Arbeiten (2 bis 8) entstehen aus der Bahn des Werkzeugs, dem Becken, dem Rumpf und Füßen, die am Boden
stehen bleiben; Arme und Beine rechnet ein Löser dazu (`fig_arbeit.gd`). Jede hat Anlauf, Halt und Durchzug und
ihre eigene Dauer. Der Aufprall liegt genau auf einer Stützstelle, die Bewegung knickt dort hart ab.

| Nr. | Arbeit | Dauer | Aufprall (Phase 0..1) | weitere Ereignisse | Treffpunkt `P.TREFFER` (x, y, z) |
| --- | --- | --- | --- | --- | --- |
| 2 | axt | 1,9 s | **0,5625** `schlag` | | 0,04 / 0,47 / 0,82 Kerbe an der Stammvorderseite |
| 4 | hacke | 2,2 s | **0,53125** `schlag` | 0,59375 `nachschlag` (die Hacke fällt nach dem Abprall zurück) | 0,06 / 0,24 / 0,92 Oberseite des Felsbrockens |
| 5 | spaten | 2,9 s | **0,171875** `stich` | 0,375 `tritt` (Fuß drückt das Blatt tiefer), 0,78125 `wurf` (Lehm fliegt nach rechts vorn) | 0 / 0 / 0,5 Einstich im Boden |
| 6 | sichel | 1,7 s | **0,40625** `schnitt` | 0,71875 `ablegen` (Bündel links neben der Figur) | 0,15 / 0,34 / 0,6 Halme |
| 7 | schere | 3,2 s | **0,0625** `schnitt` | acht weitere `schnitt` (0,125 · 0,1875 · 0,3125 · 0,375 · 0,4375 · 0,5625 · 0,625 · 0,6875), 0,84375 `vlies` | 0,05 / 0,6 / 0,5 Flanke des Schafs |
| 8 | hammer | 1,6 s | **0,25** `schlag` | 0,59375 `schlag` (leichter) | −0,05 / 0,88 / 0,5 Kopf des Pfostens |
| 3 | tragen | Weg | | 0 und 0,5 `tritt` (linke, rechte Ferse setzt auf) | |

Phase = `INSTANCE_CUSTOM.x / TAU`. Alles steht in `fig_posen.gd`:

- `P.AUFPRALL[nr]`: die Phase des Schlags, auf den es ankommt.
- `P.EREIGNISSE[nr]`: alle Augenblicke als `[Phase, Name]`.
- `P.ereignisse(nr, takt_alt, takt_neu)`: Namen der Ereignisse, die in diesem Bild fällig wurden.
- `P.TREFFER[nr]`: wo das Werkzeug aufkommt, im Raum der Figur (+Z vorn, +X links, Meter). Dort gehört der
  Rohstoff hin: Stammvorderseite, Felsoberseite, Halme. Das Schaf steht quer vor der Figur, seine Mitte 0,34
  hinter dem Treffpunkt.
- `P.WZ_SPITZE[nr]`: Schneide oder Spitze des Werkzeugs im Raum der rechten Hand, für Funken:
  `FigRig.gelenk_xf(P.rig(), nr, phase, P.HR) * P.WZ_SPITZE[nr]`.

```gdscript
var neu := takt + P.TEMPO[P.AXT] * delta
for name in P.ereignisse(P.AXT, takt, neu):          # "schlag"
	baum.ruettle()                                    # Späne und Ton genau jetzt
	spaene.an(figur_xf * P.TREFFER[P.AXT])
takt = fposmod(neu, TAU)
mm.set_instance_custom_data(i, Color(takt, P.AXT, keim, 0.0))
```

Die Figur so stellen, dass der Rohstoff bei `figur_xf * P.TREFFER[nr]` liegt. Für einen Stamm mit Halbmesser r an
`ort` und eine Figur, die mit `gier` auf ihn schaut:
`figur_ort = ort - Basis(Vector3.UP, gier) * (P.TREFFER[P.AXT] + Vector3(0, 0, r))` (Höhe danach auf den Boden).

Die Schar meldet dasselbe als Signal: `schar.ereignis.connect(func(id, name): …)`.

Weitere Augenblicke (Fassung 2) für Schritt-, Stoß- und Landungs-Töne stehen getrennt in `P.MEHR_AUGENBLICKE`,
damit `P.EREIGNISSE` und damit die Ton-Zuordnung im Kern unverändert bleiben. `P.augenblicke(nr, alt, neu)` gibt
`ereignisse` plus diese zurück, `P.alle_augenblicke(nr)` die ganze Liste:

| Nr. | Tätigkeit | Phase | Name |
| --- | --- | --- | --- |
| 1, 10, 18, 19 | gehen, marsch, laufen, waffe_tragen | 0 und 0,5 | `tritt` (linke, rechte Ferse) |
| 12 | saeen | 0 und 0,5 `tritt`, 0,40625 | `wurf` |
| 13 | jubeln | 0,34375 und 0,84375 | `landung` |
| 20 | angriff | 0,5 | `stoss` |
| 21 | block | 0,4375 | `parade` |
| 11 | ueben | 0,25 und 0,40625 | `stoss` |
| 25 | bogen | 0,6875 (`P.BOGEN_SCHUSS`) | `schuss` |
| 27 | horn | 0,25 (`P.HORN_TON`) | `horn` |

### Feinere Körper (Fassung 3)

Die gemeinsamen Bausteine in `fig_netz.gd` (`_beine2`, `_arme2`, `_kopf2`, `_rumpf`, Haare) sind feiner geworden;
alle Figuren, die darauf bauen (Insulaner, Wächter, Truppen, Helden), bekommen das von selbst:

- Beine und Arme mit 8 statt 6 Kanten, Wade und Fessel statt eines Kegels, Knie und Ellbogen als Kugel, die die Beuge schließt.
- Stiefel mit Schaftrand und Riemen über dem Rist.
- Hände mit zwei Fingergruppen und einem Daumen in zwei Gliedern.
- Kopf runder (10 Kanten), Kinn, Nasenflügel, Ohrmuschel; Haare als Kappe um den Hinterkopf statt als Kästen.
- Rumpf mit 10 Kanten und einem Halsausschnitt mit zwei Kragenecken.

Dreiecke: Insulaner etwa 1970 bis 2030 (vorher 1430 bis 1490), Wächter etwa 1740 bis 1820 (vorher 1290 bis 1370),
Helden 2145 bis 2695 (Grenze 3000, mindestens 1,1-mal Wächter). Gelenke, Masken, Gruppen und Maße sind unverändert.

### Truppen (Fassung 3)

Drei Erscheinungen auf demselben Gerüst, mit demselben Material und denselben `INSTANCE_CUSTOM`-Werten. Aufruf wie
der Wächter, der Schlüssel ist fest mit dem Kern abgestimmt:

```gdscript
mm.mesh = FigNetz.truppe("bogenschuetze", farbe, form)   # oder "speertraeger", "spaeher"; sonst null
mi.material_override = FigRig.material(P.rig())
var id := schar.truppe("spaeher", farbe, form)            # in der Schar
```

| Schlüssel | Aussehen | Dreiecke | stehen | gehen / laufen | Angriff | eigenes |
| --- | --- | --- | --- | --- | --- | --- |
| `bogenschuetze` | schlank: Leinenkittel, Wams in Volksfarbe, Jagdhut mit Feder, Armschutz, Köcher, Langbogen links | etwa 2180 | `warten` | `gehen` / `laufen` | `bogen` | `bogen` |
| `speertraeger` | breit: gestepptes Wams, Schulterpolster, Wickelgamaschen, Hirnhaube, kleiner Rundschild mit Volkszeichen, langer Speer mit Wimpel | etwa 2150 | `wache` | `marsch` / `waffe_tragen` | `angriff` | `block`, `ueben` |
| `spaeher` | leicht: kurzer Kittel, Umhang, Kapuze auf, Signalhorn an der Hüfte, Dolch, Tasche | etwa 1760 | `umsehen` | `gehen` / `laufen` | `horn` (Signal statt Kampf) | `spaehen`, `horn` |

`FigTruppen.TAETIGKEIT[schluessel]` (`fig_truppen.gd`) gibt diese Zuordnung als Nummern: `stehen`, `ruhe` (Folge
zum Abwechseln), `gehen`, `laufen`, `angriff`, `jubel`, `sonder`. Der Speerträger passt auf alle Bewegungen des
Wächters (Speer rechts, Schild links, Speerfuß an derselben Stelle).

**Bogenschuss** (`P.BOGEN`, 2,6 s): Die Figur blickt zum Ziel (+Z) und stellt sich selbst seitlich. Der Pfeil
steckt im Mesh und erscheint von selbst: ab Phase 0,125 in der Zughand, ab 0,46875 mit gespannter Sehne, bei
`P.BOGEN_SCHUSS` (0,6875, Augenblick `schuss`) ist er fort. Genau dann den fliegenden Pfeil starten:

```gdscript
for name in P.augenblicke(P.BOGEN, takt, neu):       # "schuss"
	var start := figur_xf * FigTruppen.abflug()         # Ursprung an der Nocke, +Z in Flugrichtung
	pfeile.neu(FigTruppen.pfeil(), start)               # kleines Mesh, Farbe je Ecke, Spitze nach +Z
```

**Horn** (`P.HORN`): Ton ab `P.HORN_TON` (0,25, Augenblick `horn`) bis etwa 0,72. Solange die Tätigkeit läuft,
liegt das Horn in der Hand, sonst hängt es an der Hüfte.

Dafür kennt der Shader zwei neue Dinge, beide ohne Wirkung auf alte Meshes: die Werkzeug-Nummern `P.WZ_PFEIL` (9),
`P.WZ_ZUG` (10), `P.WZ_HORN` (11), und Teile mit `UV2.x = P.WZ_NICHT + n` (32 + n), die immer sichtbar sind,
außer die Tätigkeit zeigt Werkzeug n (ruhende Sehne, Horn an der Hüfte). Das gezeigte Werkzeug darf innerhalb
eines Durchlaufs wechseln (Pfeil).

Vorschau: `godot --audio-driver Dummy --screen 1 --path . res://scenes/aufbau/demo_truppen.tscn`, Standbilder mit
`-- --bilder=<ordner>`, Film mit `--write-movie <datei.avi> --fixed-fps 30 … -- --film` (oder `--film=<schlüssel>`).

### Last

Beim Tragen sitzt die Last in der Kiepe. `FigNetz.last(r)` (0 Holz, 1 Lehm, 2 Wolle, 3 Getreide, 4 Erz) mit
demselben Material, derselben Lage und denselben `INSTANCE_CUSTOM`-Werten wie die Figur zeichnen: Sie folgt dann
jeder Bewegung.

### Schaf und Vogel

`FigNetz.schaf()` mit `FigRig.material(T.schaf())`, `FigNetz.vogel()` mit `FigRig.material(T.vogel())`
(`T` = `fig_tiere.gd`), gleiche Kanäle.

| Nr. | Schaf | Tempo | Weg | Nr. | Vogel | Tempo |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | stehen | 1,4 | | 0 | sitzen | 2,2 |
| 1 | gehen | 6,4 | 0,76 | 1 | picken | 5,0 |
| 2 | grasen | 1,5 | | 2 | huepfen | 9,0 |
| 3 | kauen | 1,8 | | 3 | fliegen | 30,0 |
| 4 | liegen | 1,1 | | 4 | gleiten | 3,0 |
| 5 | huepfen (Lamm) | 8,5 | 0,7 | | | |
| 6 | rennen | 11,0 | 1,5 | | | |

Lamm = Schaf auf 0,58 skaliert.

## Variante a: die Schar

Nimmt die ganze Verwaltung ab: Überblenden, Schritte passend zum Weg, wechselnde Ruheposen, kleine Unterschiede
in Größe, Tempo und Farbton. Zeichnet je Mesh ein MultiMesh, das von selbst wächst.

```gdscript
const FigSchar = preload("res://scripts/aufbau/inhalt/figuren/fig_schar.gd")
var schar := FigSchar.new()
schar.boden = func(x, z): return welt.ground(x, z)     # optional
add_child(schar)
var id := schar.insulaner(farbe, form)                  # oder waechter(), schaf(), vogel()
schar.setze(id, ort, gier)
schar.gehe(id, ziel)                                    # meldet angekommen(id)
schar.spiele(id, "axt")                                 # Name oder Nummer
schar.last(id, 0)                                       # sichtbar, solange die Figur trägt
schar.ruhe(id)                                          # wechselt von selbst zwischen den Ruheposen
```

`fig_heide.gd` setzt darauf eine Herde und Vögel: `heide.herde(mitte, radius, anzahl)`,
`heide.voegel(mitte, radius, anzahl)`, `heide.scheuche(ort)`.

## Gelenke anzapfen

`FigRig.gelenk_xf(P.rig(), nr, takt / TAU, P.HR)` gibt die Lage eines Gelenks im Raum der Figur (hier die rechte
Hand), derselbe Weg wie im Shader. Für Funken am Werkzeug oder ein Zeichen über dem Kopf.

Gelenke der Menschen: `W` Wurzel, `R` Rumpf, `K` Kopf, `OL`/`UL`/`OR`/`UR` Arme, `HL`/`HR` Hände, `BL`/`SL`/`BR`/`SR`
Beine, `FL`/`FR` Füße (die Stiefel bleiben flach am Boden, auch wenn das Knie beugt), `LA` Last.

## Technik

- Die Posen-Textur hält je Tätigkeit 64 Stützstellen (Tiere 24), dazwischen mischt der Shader. Gespeichert sind
  Drehvektoren (Achse mal Winkel): Sie lassen sich auch bei schnellen Schwüngen ohne Sprung mischen und kosten im
  Shader weniger als drei Euler-Drehungen.
- Die Arbeiten rechnet `fig_arbeit.gd` einmal beim ersten Gebrauch durch (zusammen etwa 0,1 s), ebenso
  `fig_gang.gd` alle übrigen Tätigkeiten außer `sitzen` (`P.LOESER`); danach kostet eine Figur dasselbe wie
  vorher: ein Mesh, ein Material, MultiMesh.
- Web und iPad (GLES3/Kompatibilität): Dort multipliziert Godot `COLOR` mit der Instanzfarbe des MultiMesh (ohne
  `use_colors` = 0, schwarz) und beleuchtet im sRGB-Raum. Darum legt `teil()` die Farbe zusätzlich roh in CUSTOM0,
  und der Shader rechnet nur außerhalb von `RENDERER_COMPATIBILITY` nach linear um. Eigene Meshes für dieses
  Material über `FigNetz.teil()` bauen, dann stimmt das von selbst.
- Kontaktbögen und Film: `godot --audio-driver Dummy --screen 1 --path . -s res://scripts/aufbau/inhalt/figuren/figuren_bogen.gd -- --bilder=<ordner> --name=<vorsilbe>`,
  Film mit `--write-movie <datei.avi> --fixed-fps 30 … -- --film`.
- Schau mit Rohstoff, Splittern und Rütteln genau im Aufprall:
  `godot --audio-driver Dummy --screen 1 --path . -s res://scripts/aufbau/inhalt/figuren/abbau_schau.gd -- --bilder=<ordner>`
  (Bögen mit acht Phasen) oder mit `--write-movie <datei.avi> --fixed-fps 30 … -- --film`.

## Neue Tätigkeit

In `fig_posen.gd` hinten an `NAMEN` und `TEMPO` anhängen, Konstante vergeben, in `P.LOESER` aufnehmen und in
`fig_gang.gd` (`_stelle`) eine Funktion schreiben: Becken, Rumpf, Kopf als Drehungen, Hände und Füße als Ziele
(`_stand`, `_greif`, `A._arm`), der Löser rechnet die Glieder. `FigGang.messung(nr)` muss unter 3 cm bleiben.
Die Textur backt sich beim Start neu.

Eine Arbeit mit Werkzeug und Standfüßen: in `fig_arbeit.gd` zwei Tabellen schreiben (Körper und Werkzeugbahn, Zeilen
aus Phase, Art der Ankunft, Größen), in `_tafel` eintragen und die Nummer in `P.ARBEIT` aufnehmen.
`FigArbeit.messung(nr)` zeigt, ob Hände und Füße ihre Ziele erreichen; der Test verlangt weniger als 3 cm.

## Vorschau und Test

```
godot --audio-driver Dummy --screen 1 --path . res://scenes/aufbau/demo_figuren.tscn
godot --audio-driver Dummy --screen 1 --path . res://scenes/aufbau/demo_figuren.tscn -- --bilder=<ordner>
godot --headless --audio-driver Dummy --path . -s res://scripts/aufbau/inhalt/figuren/figuren_test.gd
```

Der Shader wird ohne Fenster nicht übersetzt: Nach Änderungen an `FigRig.SHADER` die Vorschau mit Fenster starten.
