# Aufbau-Inhalt: Tageszeit, Wetter und Himmel

Eigenständige Bibliothek für den neuen Aufbau (docs/aufbau_neu.md). Alles aus dem Code, Low Poly, keine Bilder,
kein HDRI, keine Wasserfläche. Hängt an keiner Spieldatei; nur die Vorschau benutzt die Nachbar-Bibliotheken
`biome` und `gebaeude`. Der Einbau geschieht von außen.

Vorschau: `scenes/aufbau/demo_wetter.tscn` – ein Tag von früh bis nachts, dann Wolken, Regen, Sturm, Nebel, Schnee,
Jahreszeiten. Tasten: Leertaste Ablauf anhalten, N weiter, 1–6 Wetter, T Uhr laufen lassen, Pfeile Uhr stellen,
J Jahreszeit, W Wind, B Blitz, V Blick wechseln.
Test: `godot --headless --audio-driver Dummy --path . res://tests/aufbau_wetter_test.tscn`

Bildfolge „Wolkenschatten haften an der Welt“ (Kamera fährt, dann weht Wind):
`godot --audio-driver Dummy --screen 1 --resolution 960x540 --path . -s res://scripts/aufbau/inhalt/wetter/demo_wolkenschatten.gd -- --aus=<Ordner>`
(noch nicht in der CI-Reihe „aufbau“ – der Eintrag in `.github/workflows/tests.yml` fehlt absichtlich, weil diese
Bibliothek keine bestehende Datei ändert).
Vorschaubilder: `… --screen 1 --resolution 1600x900 res://scenes/aufbau/demo_wetter.tscn -- --shots=<ordner>`

## Schnittstelle

```gdscript
const Wetter = preload("res://scripts/aufbau/inhalt/wetter/wetter.gd")

var wetter = Wetter.new()
add_child(wetter)                              # bringt Himmel, Licht, Wolken, Regen, Schnee mit
wetter.kamera = kamera                         # Regen und Wolken folgen ihr (sonst: Kamera des Bildes)

wetter.setze_zeit(7.5)                         # Uhrzeit 0..24, sofort
wetter.tageslaenge = 600.0                     # ein Tag in 10 Minuten; 0 = die Uhr steht
wetter.setze("regen", 0.8, 6.0)                # Art, Stärke 0..1, Übergang in Sekunden
wetter.setze_wind(1.2, Vector2(1, 0.3))        # 0 still, 1 leicht, 3 Sturm; Richtung (x, z)
wetter.setze_jahreszeit("herbst", 20.0)        # Name oder 0..4, Übergang in Sekunden

wetter.melde_windmaterial(BiMesh.material())   # Bäume, Korn, Fahnen wiegen mit diesem Wind
wetter.belege(gelaende, true)                  # Nässe, Schnee, Jahreszeit; true = Mesh wiegt im Wind
wetter.belege(haeuser)

haus.add_child(wetter.lichter.fenster(0.5, 0.54))   # Scheibe knapp vor die Wand setzen
platz.add_child(wetter.lichter.fackel())

wetter.nacht()                                 # 0 Tag … 1 Nacht, z. B. für Schlafenszeit
wetter.donner.connect(func(staerke): …)        # hier hängt der Aufbau seinen Ton an
speicher["wetter"] = wetter.stand()            # und zurück: wetter.lade(speicher["wetter"])
```

Wetterarten (`Wetter.ARTEN`): `klar`, `wolkig`, `regen`, `schnee`, `nebel`, `sturm`. Jede Art ist nur ein Satz
Zielwerte für sieben Kanäle (`wolken`, `regen`, `schnee`, `nebel`, `dunkel`, `wind`, `blitz`, siehe
`Wetter.ziel(art, staerke)`); alles gleitet dorthin. `wetter.sofort()` springt ans Ziel (Spielstand, Vorschaubilder).

Wichtig: Nur **eine** Lichtstimmung in die Szene hängen. `wetter.gd` ersetzt `biome/bi_stimmung.gd`; zur
Stilstunde (17:36 im Sommer, der Anfangswert) ist das Licht dasselbe wie dort (Sonne `#ffd3a3`, Stärke 2,15,
Sättigung 0,82, Kontrast 1,06, Belichtung 0,97).

## Was es kann

| Thema | Wirkung |
| --- | --- |
| Tageszeit | Sonne zieht von Osten (+X) über Süden (+Z) nach Westen (-X); Lichtfarbe, Schattenwinkel und Himmel folgen. Warme Dämmerung, blau-violette Nacht, die nie schwarz wird. Nachts scheint der Mond (eigener Schatten), dazu Sterne. |
| Himmel | Farbverlauf Zenit → Horizont → Boden, Sonne und Mond als Achtecke, Sterne als Rauten (`we_himmel.gdshader`). |
| Wolken | bis zu 26 Low-Poly-Wolken in vier Formen, ziehen mit dem Wind, Dichte 0..1; die ersten neun werfen ziehende Schatten. Die Wolken haften an der Welt (Raster, das sich alle 2 · `radius` wiederholt); die Kamera wählt nur den Ausschnitt, Wolken und Schatten fahren nicht mit ihr mit. |
| Regen | fallende Striche, mit dem Wind schräg; Boden und Dächer werden dunkler und schimmern im flachen Blick. Keine Pfützen, keine Wasserfläche. Nässe wächst im Regen und trocknet danach. |
| Schnee | fallende Flocken; dünne weiße Schicht, zuerst in Flecken auf flachem Boden, dann auf Dächern und Kronen, nie an steilen Wänden. Bleibt im Winter liegen, schmilzt sonst. |
| Nebel | Tiefennebel: Das Land verschwindet nach hinten, der Himmel mit. |
| Wind | eine Stärke für alles: gemeldete Materialien (Bäume, Korn, Fahnen), Wolkenzug, Neigung von Regen und Schnee, Züngeln der Flammen. Das Wetter legt seinen Teil auf den Grundwind (`wetter.wind()`). |
| Sturm | dichte Wolken, starker Wind, schräger Regen, vereinzelt Blitze: kurzes kühles Licht mit Nachzucken, Signal `blitz`, etwas später `donner`. `blitz_hell = 0` schaltet das Aufblitzen ab (Lichtempfindlichkeit), der Donner bleibt. |
| Jahreszeit | Frühling, Sommer, Herbst, Winter: färbt alles Grüne um (hell, unverändert, rostig, fahl), dazu Sonnenhöhe und Tageslänge. Holz, Stein, Korn und Dächer bleiben. |
| Lichter | Fenster, Fackeln, Feuerstelle. Fenster gehen in der Dämmerung in drei Gruppen nacheinander an, auch bei dunklem Sturm am Tag. Fackelschein (OmniLight3D ohne Schatten) wächst mit der Nacht und flackert ruhig. |

## Teile

Jedes Teil läuft auch allein, ohne `wetter.gd`.

| Datei | Inhalt |
| --- | --- |
| `wetter.gd` | Schnittstelle: Uhr, Wetterarten, Wind, Jahreszeit, Blitz, Spielstand; verbindet alle Teile |
| `we_himmel.gd`, `we_himmel.gdshader` | Umgebung, Sonne, Mond, Fülllicht, Blitzlicht; `setze_zeit`, `setze_bedeckung`, `setze_nebel`, `nacht()`, `sonnenhoehe()` |
| `we_wolken.gd`, `we_wolke.gdshader` | Wolken: `setze_dichte`, `setze_wind`, `schatten`, `mitte`, `radius`, `hoehe`, `welt_ort(i)` |
| `we_niederschlag.gd`, `we_niederschlag.gdshader` | Regen und Schnee als ein Mesh aus 3.600 Flächen, bewegt im Vertex-Shader: `Niederschlag.neu("regen")`, `setze_menge`, `setze_wind`, `kasten` |
| `we_decke.gd`, `we_decke.gdshader` | Nässe, Schnee, Jahreszeit als `material_overlay` über fremden Meshes: `belege`, `loese`, `setze_nass`, `setze_schnee`, `setze_saison` |
| `we_lichter.gd`, `we_leuchten.gdshader` | `fenster(breite, höhe)`, `fackel()`, `feuerstelle()`, `schein()`, `setze_nacht` |
| `we_farben.gd` | Stützpunkte des Tages (`TAG`), Jahreszeiten (`SAISON`), alle Farben |
| `demo_wetter.gd` | Vorschau und Vorschaubilder |

## Hinweise für den Einbau

- **Decke:** Die Meshes brauchen Vertexfarben in sRGB, wie in `biome` und `gebaeude`. Die Decke fasst kein fremdes
  Material an und wird abgenommen, sobald nichts zu zeigen ist (trocken, schneefrei, Sommer) – dann kostet sie
  nichts. Liegt sie, wird jedes belegte Mesh ein zweites Mal gezeichnet. Später hinzugefügte Meshes neu belegen.
  Nicht auf Baustellen mit `material_schnitt` legen (die Decke kennt den Schnitt nicht). Eigene Teile, die frei
  bleiben sollen, bekommen `set_meta("wetter_frei", true)`.
- **Wind:** `melde_windmaterial` erwartet die Uniformen `wind` (float) und `wind_richtung` (vec2) wie in
  `bi_wind.gdshader`. `biome/fx/fx_wind.tscn` stellt dasselbe Material: nur eines von beiden den Wind führen lassen.
- **Kamera des Aufbaus:** Aus 38° bis 70° Neigung sieht man den Himmel kaum; Tageszeit und Wetter zeigen sich dort
  über Lichtfarbe, Schatten, Wolkenschatten, Regen, Decke und Lichter. Sonne, Mond und Sterne kommen bei flachem
  Blick ins Bild (Demo, Taste V).
- **Web:** kein Partikelsystem, keine Instanz-Uniformen; Schatten der Sonne sind im Kompatibilitäts-Renderer aus
  (wie in `bi_stimmung.gd`).
- **Ton:** Diese Bibliothek bringt keine Töne mit. Regenrauschen, Wind und Donner hängt der Aufbau an
  `art_geaendert`, `wert("regen")`, `wind()` und `donner`.
- **Bewegung reduzieren:** `blitz_hell = 0`, `tageslaenge` nach Wunsch, `setze_wind` klein halten.
