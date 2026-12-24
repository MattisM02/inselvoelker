# Figuren-Bibliothek für den Aufbau

Insulaner, Wächter, Schafe und Vögel aus dem Code: Low Poly, flache Flächen, Farbe je Ecke, keine Texturen, keine
Konturen. Eigenständig; hängt an keiner Spiel-Datei und ändert keine.

| Datei | Inhalt |
| --- | --- |
| `fig_rig.gd` | Gerüst, gebackene Posen-Textur, der eine Shader, `material(rig)` |
| `fig_posen.gd` | Gelenke und Tätigkeiten der Menschen, Nummern, Tempo, Schrittlängen |
| `fig_tiere.gd` | dasselbe für Schaf und Vogel |
| `fig_netz.gd` | Meshes: `insulaner`, `waechter`, `last`, `schaf`, `vogel` |
| `fig_schar.gd` | Schau-Variante: verwaltet und zeichnet beliebig viele Figuren |
| `fig_heide.gd` | Herde und Vögel, die von selbst leben |
| `demo_figuren.gd`, `scenes/aufbau/demo_figuren.tscn` | Vorschau |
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
| z | Keim 0..1 für kleine Farbunterschiede (Haut, Haar, Stoff). 0 = Grundfarben. |
| w | Überblenden: alte Tätigkeit + ihr Anteil 0..0,99. 0 = hart umschalten. |

Das Werkzeug steckt im Mesh und erscheint von selbst mit der passenden Tätigkeit. Der Wächter
(`FigNetz.waechter(farbe, form)`) trägt Speer und Schild immer.

### Tätigkeiten der Menschen

| Nr. | Name | Zeigt | Tempo (rad/s) | Weg je Durchlauf |
| --- | --- | --- | --- | --- |
| 0 | warten | steht, atmet | 1,6 | |
| 1 | gehen | | 8,6 | 1,26 |
| 2 | axt | Holzen, seitlicher Hieb | 5,2 | |
| 3 | tragen | Kiepe auf dem Rücken | 7,6 | 0,98 |
| 4 | hacke | Stein klopfen, über Kopf | 4,6 | |
| 5 | spaten | Lehm graben und werfen | 3,6 | |
| 6 | sichel | Ernten, tief gebückt | 5,6 | |
| 7 | schere | Schafe scheren, kniend | 6,4 | |
| 8 | hammer | Bauen | 7,4 | |
| 9 | wache | Wächter: Speer bei Fuß | 1,2 | |
| 10 | marsch | Wächter: Gleichschritt | 7,4 | 1,2 |
| 11 | ueben | Wächter: Stoß und Deckung | 4,4 | |
| 12 | saeen | Säen im Gehen, Saatbeutel | 4,2 | 0,86 |
| 13 | jubeln | zwei Hüpfer, Arme hoch | 7,0 | |
| 14 | umsehen | Ruhe-Variante | 1,3 | |
| 15 | strecken | Ruhe-Variante | 1,5 | |
| 16 | stirn | Ruhe-Variante: Stirn wischen | 1,7 | |
| 17 | sitzen | Ausruhen am Boden | 1,0 | |
| 18 | laufen | | 12,0 | 2,1 |
| 19 | waffe_tragen | Wächter: locker unterwegs | 7,6 | 1,2 |
| 20 | angriff | Wächter: Stoß | 5,0 | |
| 21 | block | Wächter: hinter dem Schild | 2,4 | |
| 22 | winken | | 6,0 | |

Die Nummern 0 bis 11 sind abgestimmt und fest (der Test prüft sie); neue kommen hinten an. Als Konstanten:
`P.WARTEN`, `P.GEHEN`, … Tempo und Weg stehen in `P.TEMPO` und `P.SCHRITT`.

- Arbeit und Ruhe: `takt += P.TEMPO[nr] * delta`.
- Gehen: `takt += strecke / P.SCHRITT[nr] * TAU`, dann rutschen die Füße nicht.
- Jede Pose steht mit der tiefsten Sohle genau auf dem Boden; der Schlag einer Arbeit fällt bei 0,60 bis 0,66 des
  Durchlaufs (für Ton und Späne).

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

## Neue Tätigkeit

In `fig_posen.gd` hinten an `NAMEN` und `TEMPO` anhängen, Konstante vergeben, in `_roh` einen Zweig schreiben.
Die Textur backt sich beim Start neu.

## Vorschau und Test

```
godot --audio-driver Dummy --screen 1 --path . res://scenes/aufbau/demo_figuren.tscn
godot --audio-driver Dummy --screen 1 --path . res://scenes/aufbau/demo_figuren.tscn -- --bilder=<ordner>
godot --headless --audio-driver Dummy --path . -s res://scripts/aufbau/inhalt/figuren/figuren_test.gd
```

Der Shader wird ohne Fenster nicht übersetzt: Nach Änderungen an `FigRig.SHADER` die Vorschau mit Fenster starten.
