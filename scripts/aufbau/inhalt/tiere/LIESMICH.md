# Tier-Bibliothek für den Aufbau

Wild, Vögel, Insekten und Hoftiere aus dem Code: Low Poly, flache Flächen, Farbe je Ecke, keine Texturen, keine Konturen.
Eigenständig; ändert keine Spiel-Datei. Vom Rest des Spiels braucht sie nur das Gerüst und den Shader der
Figuren-Bibliothek (`figuren/fig_rig.gd`, Bausteine aus `figuren/fig_netz.gd`). Den kleinen Singvogel gibt es
dort (`fig_tiere.gd`); die Schafe stehen seit Runde 2 auch hier (`schaf`, `widder`, `lamm`, `heidschnucke`), mit
Wolle, Knien, Ohren und dem ganzen Leben, und lösen das einfache Schaf der Figuren-Bibliothek ab.

| Datei | Inhalt |
| --- | --- |
| `tier_art.gd` | Katalog: Art → Mesh, Gerüst, Material, Tätigkeiten, Tempo; Besetzung je Lebensraum |
| `tier_vier.gd` | Vierbeiner: Reh, Rehbock, Kitz, Hirsch, Wildschwein, Frischling, Fuchs, Dachs, Ziege, Steinbock, Schaf, Widder, Lamm, Heidschnucke, Kuh, Rind, Kalb, Schwein, Esel, Pferd, Fohlen, Hund, Katze, Hausziege, Ziegenbock, Zicklein, Ferkel, Ochse, Pony, Hirschkuh, Wolf |
| `tier_klein.gd` | Kleintiere: Hase, Feldhase, Kaninchen, Eichhörnchen, Murmeltier, Maus, Igel, Wiesel, Frosch, Marder, Biber, Otter, Kröte |
| `tier_vogel.gd` | Vögel: Krähe, Taube, Steinadler, Bussard, Rebhuhn, Fasan, Storch, Ente, Erpel, Gans, Huhn, Hahn, Reiher, Kranich, Schwan, Küken, Eule, Elster, Spatz, Amsel, Auerhahn, Falke |
| `tier_insekt.gd` | Insekten: Schmetterling, Weißling, Zitronenfalter, Bläuling, Biene, Hummel, Libelle, Marienkäfer, Pfauenauge, Admiral |
| `tier_leben.gd` | Das Leben: Tiere ruhen, äsen, wandern, sichern, fliehen, fliegen auf und kreisen von selbst |
| `demo_tiere.gd`, `scenes/aufbau/demo_tiere.tscn` | Vorschau je Lebensraum |
| `tiere_test.gd` | Test |
| `tiere_bench.gd` | Messung: Zeit von `schritt()` bei 700 Tieren |

## Arten

1 Einheit = 1 m. Ursprung am Boden in der Mitte, Blick nach +Z. Kein Skalieren nötig; Jungtiere sind dieselbe
Art auf etwa 0,55 skaliert.

| Lebensraum | Art | Name im Code | Höhe | scheu (m) | Besonderes |
| --- | --- | --- | --- | --- | --- |
| Wald | Reh | `reh` | 0,8 | 10 | hebt beim Sichern einen Lauf, weißer Spiegel |
| Wald | Rehbock | `rehbock` | 0,8 | 10 | kurzes Gehörn |
| Wald | Hirsch | `hirsch` | 1,3 | 11 | Geweih, dunkler Hals |
| Wald | Wildschwein | `wildschwein` | 0,8 | 6 | wühlt statt zu äsen, Hauer, Borstenkamm |
| Wald | Fuchs | `fuchs` | 0,45 | 8 | buschiger Schwanz; Hasen, Kaninchen, Mäuse und Eichhörnchen weichen ihm |
| Wald | Hase | `hase` | 0,25 | 6 | |
| Wald | Eichhörnchen | `eichhoernchen` | 0,13 | 5 | frisst aufgerichtet, Schwanz über dem Rücken |
| Fels | Ziege | `ziege` | 0,8 | 7 | helle Bergziege, Hörner, Bart |
| Wald | Schmetterling | `schmetterling` | Spannweite 0,2 | 1,2 | gaukelt, sitzt lange mit langsam schlagenden Flügeln |
| Fels | Murmeltier | `murmeltier` | 0,32 | 7 | macht Männchen |
| Fels | Steinadler | `steinadler` | Spannweite 2,0 | nie | kreist in 7 bis 10 m Höhe und landet nicht; Kleintiere weichen ihm |
| Wiese, Korn | Feldhase | `feldhase` | 0,26 | 8 | lange Ohren mit dunkler Spitze |
| Wiese, Korn | Maus | `maus` | 0,07 | 3 | |
| Wiese | Biene | `biene` | 0,05 | 0,8 | kleiner Schwarm, schwebt meist vor der Blüte |
| Wiese | Libelle | `libelle` | Spannweite 0,26 | 1,5 | schnell und gerade, steht in der Luft |
| Wiese | Weißling | `weissling` | Spannweite 0,2 | 1,2 | heller Schmetterling |
| Korn | Rebhuhn | `rebhuhn` | 0,22 | 5 | Kette am Boden, fliegt flach und kurz auf |
| Heide | Kaninchen | `kaninchen` | 0,23 | 5 | lebt im Rudel |
| Heide | Krähe | `kraehe` | 0,26 | 7 | Trupp am Boden, fliegt auf und landet woanders |
| Hof | Huhn | `huhn` | 0,38 | 2,2 | pickt; fliegt nicht, rennt flatternd davon |
| Hof | Hahn | `hahn` | 0,45 | 2,2 | Kamm, Sichelschwanz, steht aufrecht |
| Hof | Kuh | `kuh` | 1,25 | zahm | gefleckt, kaut im Liegen wieder |
| Hof | Schwein | `schwein` | 0,65 | zahm | wühlt |
| Hof | Esel | `esel` | 1,0 | zahm | |
| Hof | Pferd | `pferd` | 1,35 | zahm | Blesse, Mähne, Schweif |
| Wald | Kitz | `kitz` | 0,45 | 10 | Jungtier des Rehs, helle Tupfen |
| Wald | Frischling | `frischling` | 0,37 | 6 | hell gestreift, wühlt, lebt im Rudel |
| Wald | Dachs | `dachs` | 0,34 | 6 | weißes Gesicht mit dunklen Streifen, wühlt |
| Wald, Wiese | Igel | `igel` | 0,18 | 3 | Stachelkleid, trippelt |
| Fels | Steinbock | `steinbock` | 0,9 | 8 | lange, nach hinten geschwungene Hörner, Bart |
| Fels, Lehm | Wiesel | `wiesel` | 0,09 | 5 | lang und dünn, macht Männchen; Mäuse weichen ihm |
| Wiese, Korn | Storch | `storch` | 0,9 | 9 | stakst auf langen roten Beinen, fliegt auf |
| Wiese | Bussard | `bussard` | Spannweite 1,3 | nie | kreist in 5 bis 7,5 m Höhe wie der Adler |
| Wiese | Hummel | `hummel` | 0,08 | 0,8 | dick, dunkel mit gelben Ringen |
| Wiese | Zitronenfalter | `zitronenfalter` | Spannweite 0,2 | 1,2 | gelber Schmetterling |
| Korn | Fasan | `fasan` | 0,33 | 6 | langer Schwanz, grüner Kopf, fliegt flach auf |
| Heide | Schaf | `schaf` | 0,66 | zahm | Wolle, dunkles Gesicht; kaut im Liegen wieder |
| Heide | Widder | `widder` | 0,73 | zahm | Schneckenhörner |
| Heide | Lamm | `lamm` | 0,42 | zahm | ganz hell, hüpft höher |
| Heide | Heidschnucke | `heidschnucke` | 0,63 | zahm | graue Wolle, schwarzes Gesicht, kleine Hörner |
| Heide | Bläuling | `blaeuling` | Spannweite 0,15 | 1,2 | kleiner blauer Schmetterling |
| Hof | Rind | `rind` | 1,28 | zahm | rotbraun, weite Hörner |
| Hof | Kalb | `kalb` | 0,8 | zahm | gefleckt, ohne Hörner |
| Hof | Fohlen | `fohlen` | 0,95 | zahm | lange Läufe, Blesse |
| Hof | Hütehund | `hund` | 0,57 | zahm | dunkel mit weißer Brust, buschiger Schwanz |
| Hof | Katze | `katze` | 0,27 | zahm | rot getigert; Mäuse und Tauben weichen ihr |
| Hof | Gans | `gans` | 0,6 | 2,5 | weiß, langer Hals; fliegt nicht, rennt flatternd; schwimmt |
| Hof | Taube | `taube` | 0,22 | 3 | Trupp am Boden, fliegt auf |
| Teich | Ente | `ente` | 0,28 | 4 | braun; schwimmt, wo das Leben Wasser kennt |
| Teich | Erpel | `erpel` | 0,3 | 4 | grüner Kopf, heller Halsring; schwimmt |
| Teich | Frosch | `frosch` | 0,1 | 2,5 | hüpft in weiten Sätzen |
| Hof | Hausziege | `hausziege` | 0,73 | zahm | braun mit hellen Flecken, kurze Hörner, Bart, Euter; kaut im Liegen wieder |
| Hof | Ziegenbock | `ziegenbock` | 0,82 | zahm | dunkel, geschwungene Hörner, Bart |
| Hof | Zicklein | `zicklein` | 0,42 | zahm | hell gefleckt, ohne Hörner, hüpft hoch |
| Hof | Ferkel | `ferkel` | 0,33 | zahm | rosig, Ringelschwanz, wühlt, lebt im Wurf |
| Hof | Ochse | `ochse` | 1,36 | zahm | schwer, hellgrau mit dunklem Maul, weite Hörner; das Zugtier |
| Hof | Pony | `pony` | 0,98 | zahm | falbfarben, helle Mähne und heller Schweif |
| Wald, Bergwald | Hirschkuh | `hirschkuh` | 1,1 | 11 | ohne Geweih, heller als der Hirsch, lebt im Rudel |
| Teich (jeder zweite), Weiher | Reiher | `reiher` | 0,9 | 10 | grau, steht lange reglos, stakst, fliegt auf; Frösche weichen ihm |
| Wiese (selten), Weiher | Kranich | `kranich` | 1,0 | 11 | grau, dunkler Kopf mit roter Kappe, hängender Schwanzbusch |
| Teich (selten), Weiher | Schwan | `schwan` | 0,9 | 3 | weiß, langer Hals; fliegt nicht, schwimmt |
| Hof | Küken | `kueken` | 0,11 | 1,5 | gelb, winzig, rennt flatternd; läuft im Trupp |
| Wald (selten), Bergwald | Eule | `eule` | 0,37 | 6 | sitzt aufrecht, großer Kopf, fliegt langsam; Mäuse weichen ihr |
| Korn (selten), Hof | Elster | `elster` | 0,23 | 6 | schwarz-weiß, langer Schwanz |
| Korn, Wiese, Hof | Spatz | `spatz` | 0,1 | 3 | kleiner brauner Trupp, fliegt schwirrend auf |
| Wald, Bergwald | Amsel | `amsel` | 0,16 | 4 | schwarz, gelber Schnabel |
| Wald (selten), Bergwald | Auerhahn | `auerhahn` | 0,5 | 8 | dunkel, grüne Brust, aufgestellter Fächerschwanz, fliegt flach auf |
| Heide (selten), Bergwald | Falke | `falke` | Spannweite 0,74 | nie | rostrot, kreist in 4 bis 6 m Höhe; Mäuse und Spatzen weichen ihm |
| Wald (selten), Bergwald | Marder | `marder` | 0,13 | 7 | dunkelbraun, gelber Kehlfleck, dicke Rute; Eichhörnchen und Mäuse weichen ihm |
| Teich (selten), Weiher | Biber | `biber` | 0,32 | 6 | platte Kelle, nagt aufgerichtet |
| Teich (selten), Weiher | Otter | `otter` | 0,2 | 7 | lang und geschmeidig, macht Männchen; Frösche und Kröten weichen ihm |
| Teich (jeder zweite), Weiher | Kröte | `kroete` | 0,13 | 2 | braun, kriecht in kurzen Hüpfern |
| Wiese, Hof | Marienkäfer | `marienkaefer` | 0,06 | 0,8 | rot mit dunklen Ringen, sitzt meist |
| Heide, Bergwald | Pfauenauge | `pfauenauge` | Spannweite 0,2 | 1,2 | rostroter Schmetterling mit blauem Rand |
| Wald, Bergwald | Admiral | `admiral` | Spannweite 0,2 | 1,2 | dunkler Schmetterling mit orangem Rand |
| Wald (selten), Bergwald | Wolf | `wolf` | 0,68 | 12 | grau, buschiger Schwanz; Rehe, Hirschkühe, Frischlinge, Hasen und Murmeltiere weichen ihm |

Zahme Tiere fliehen nie; kommt jemand näher als 3 m, heben sie nur den Kopf.

### Welche Art in welche Landschaft

`Art.BIOM` nennt je Landschaft des Aufbaus (`wiese`, `wald`, `fels`, `lehm`, `korn`, `heide`) die Arten, die dort
frei im Gelände stehen können, häufige zuerst. `Art.LEBENSRAUM` gibt dazu eine fertige Besetzung mit Anzahl und
Rudel, zusätzlich für `hof` und `teich`.

Das Spiel besiedelt `wald`, `fels`, `wiese`, `korn`, `heide` und `teich` aus `Art.LEBENSRAUM`; was dort steht,
erscheint sofort im Spiel. `hof`, `bergwald` und `weiher` besiedelt bisher nur die Vorschau. Ein vierter Wert im Eintrag
macht eine Art selten: `["wolf", 1, false, 0.2]` heißt, der Wolf kommt nur an jedem fünften Waldfleck vor
(aus dem Keim des Lebens gewürfelt, also auf jedem Gerät gleich).

### Wie viele Tiere: `Art.DICHTE`

Ein Wert stellt die ganze Tierwelt dichter oder dünner: `DICHTE` in `tier_art.gd` (Stand 26.12.2026: `0.25`,
Mattis: „Mache Tiere viel seltener“). Er ist der Anteil der Flecken, an denen eine Art vorkommt: `1.0` setzt jede
Art an jeden Fleck wie früher, `0.25` nur an jeden vierten. Kommt eine Art vor, dann in ihrer üblichen Zahl – ein
Rudel bleibt ein Rudel, ein Schwarm ein Schwarm. Ganz leer bleibt kein Fleck: Würfelt er niemanden, lebt dort eine der gewöhnlichen Arten. Bei seltenen Arten zählt Dichte mal ihr vierter Wert. Gewürfelt
wird aus dem Keim des Lebens: gleicher Keim, gleiche Tiere auf jedem Gerät.

Ausgenommen sind der Lebensraum `hof` (`Art.DICHTE_VOLL`) und alles, was gezielt mit `tier()`, `rudel()` oder
`schwarm()` gesetzt wird (Hoftiere an Gebäuden, scherbare Schafe, die Tiere der Lehmgrube). `leben.dichte`
überschreibt den Wert für ein einzelnes Leben; die Vorschau und der Test stellen dort `1.0` ein, um jede Art zu
zeigen. Standardkarte (Keim 7): 501 Stück Wild bei `1.0`, 112 bei `0.25`. Vergleichsbilder an festen Stellen:
`godot --audio-driver Dummy --screen 1 --path . res://tools/tiere_dichte_shots.tscn -- --out=<ordner>`.

### Sparsam rechnen

`schritt()` rechnet nur, was man sieht, in jedem Bild (Stand 26.12.2026):

- Tiere außerhalb aller Blicke (mehr als 5 m neben dem Bild) leben nur jedes vierte Bild weiter, dann mit der
  aufgesammelten Zeit: gleiches Tempo, gleiche Wege, nur seltener gerechnet. Kommt eins ins Bild, läuft es spätestens
  nach drei Bildern wieder in jedem Bild. `leben.sparsam = false` schaltet das ab.
- Die Kameras sucht das Leben selbst (alle aktiven `Camera3D` seiner 3D-Welt, alle zwei Sekunden neu; am geteilten
  Bildschirm beide Blicke). Wer es genauer will, setzt `leben.kameras = [kamera, …]`. Ohne Kamera (Tests ohne Bild)
  rechnen alle Tiere jedes Bild, wie früher.
- Die Bodenhöhe (`boden`) wird nur gemessen, wenn sich das Tier bewegt hat. Ändert sich das Gelände unter einem
  stehenden Tier, stimmt seine Höhe erst wieder, wenn es weitergeht oder mit `setze()` versetzt wird.
- Jedes Tier hat einen festen Platz in seinem MultiMesh; neu vergeben wird nur nach `tier()`, `entferne()` oder
  `raeume()`. Im Bild entstehen keine Listen oder Wörterbücher mehr.
- Falter, Bienen und Libellen schauen wie das übrige Wild viermal je Sekunde nach Störern statt in jedem Bild.

Das Leben der Tiere ist reine Ansicht (jedes Gerät rechnet es mit seiner Bildrate für sich); gleich auf jedem Gerät
ist, wo welche Tiere stehen (`besiedle()` aus dem Keim). Bei festem Zeitschritt ohne Kamera läuft es Bild für Bild
gleich ab.

| Messung | vorher | jetzt |
| --- | --- | --- |
| Spiel, Standardkarte, 578 Tiere (Dichte 1,0): `schritt()` je Bild | 9,3 ms | 2,9 ms |
| … Bilder je Sekunde | 43 | 67 |
| Spiel, Standardkarte, 189 Tiere (Dichte 0,25): `schritt()` je Bild | 3,0 ms | 0,85 ms |
| … Bilder je Sekunde | 69 | 85 |
| `tiere_bench.gd`, 701 Tiere, ohne Bild | 7,2 ms | 2,8 ms |

Nachmessen: `godot --audio-driver Dummy --screen 1 --path . res://tools/tiere_schritt_messung.tscn` (im Spiel) und
`godot --headless --audio-driver Dummy --path . -s res://scripts/aufbau/inhalt/tiere/tiere_bench.gd` (nur die
Bibliothek; mit `-- --alle` ohne Sparen).

Jedes Tier hat 270 bis 1 450 Flächen (Insekten um 300, Vögel und Kleintiere um 550, Vierbeiner um 1 100; der Test erlaubt höchstens 1 500): Schulter und Keule, Knie, spitze Ohren
mit heller Innenseite, Augen mit Glanzpunkt; Vögel mit Schenkeln und gefächertem Schwanz.

## Variante b: eigenes MultiMesh (für den Aufbau)

Je Art ein Mesh und ein Material, Bewegung im Vertex-Shader. Dieselben Kanäle wie bei den Figuren.

```gdscript
const Art = preload("res://scripts/aufbau/inhalt/tiere/tier_art.gd")

var mm := MultiMesh.new()
mm.transform_format = MultiMesh.TRANSFORM_3D
mm.use_custom_data = true
mm.mesh = Art.netz("reh")
mm.instance_count = 40
var mi := MultiMeshInstance3D.new()
mi.multimesh = mm
mi.material_override = Art.material("reh")
# je Bild und Tier:
mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, gier, 0)), ort))
mm.set_instance_custom_data(i, Color(takt, Art.nummer("reh", "aesen"), keim, 0.0))
```

`INSTANCE_CUSTOM`:

| Kanal | Bedeutung |
| --- | --- |
| x | Takt: Phase im Bogenmaß, ein Durchlauf = TAU. Auf 0..TAU begrenzen (`fposmod`). |
| y | Tätigkeit als Zahl (Tabellen unten) |
| z | Keim 0..1 für kleine Unterschiede im Fell. 0 = Grundfarbe. |
| w | Überblenden: alte Tätigkeit + ihr Anteil 0..0,99. 0 = hart umschalten. |

- Am Ort: `takt += Art.tempo(art, nr) * delta`.
- Unterwegs: `takt += strecke / Art.schritt(art, nr) * TAU`, dann rutschen die Hufe nicht.
- `Art.hoehe(art)` und `Art.laenge(art)` geben die Maße, `Art.werte(art)` alle Werte der Art (auch `scheu`, `zahm`).

### Tätigkeiten der Vierbeiner

Für Reh, Rehbock, Hirsch, Wildschwein, Fuchs, Ziege, Kuh, Schwein, Esel, Pferd. Konstanten in `tier_vier.gd`
(`Vier.STEHEN` …).

| Nr. | Name | Zeigt | Tempo (rad/s) | Weg je Durchlauf |
| --- | --- | --- | --- | --- |
| 0 | stehen | atmet, entlastet einen Hinterlauf, sieht sich um, schüttelt den Kopf, Ohren und Schwanz spielen | 1,4 | |
| 1 | gehen | Kreuzgang, Kopf nickt, Schultern drehen mit, Schwanz schwingt nach | 6,2 | 4 · Beinlänge · sin(w), Reh 0,82 |
| 2 | aesen | Kopf am Boden, rupft; Wild- und Hausschwein wühlen | 1,5 | |
| 3 | sichern | Kopf hoch, lauscht, blickt ruckartig links und rechts | 1,1 | |
| 4 | liegen | Läufe untergeschlagen | 1,0 | |
| 5 | fliehen | Galopp, Ohren angelegt, Schwanz hoch | 13,0 | Reh 2,3 |

Das Tempo gilt mal `takt` der Art (Fuchs 1,5, Kuh 0,8); `Art.tempo()` rechnet das ein.

### Tätigkeiten der Kleintiere

Für Hase, Feldhase, Kaninchen, Eichhörnchen, Murmeltier, Maus. Konstanten in `tier_klein.gd` (`Klein.SITZEN` …).

| Nr. | Name | Zeigt | Tempo (rad/s) | Weg je Durchlauf |
| --- | --- | --- | --- | --- |
| 0 | sitzen | sieht sich um, putzt sich das Gesicht, Ohren drehen nach | 1,6 | |
| 1 | hoppeln | ein Hopser je Durchlauf | 7,0 | Hase 0,5 |
| 2 | fressen | Kopf am Boden; Eichhörnchen, Murmeltier und Maus aufgerichtet mit den Pfoten am Maul | 1,8 | |
| 3 | maennchen | richtet sich auf, schaut links und rechts, sinkt wieder | 0,9 | |
| 4 | fliehen | lange flache Sätze, Ohren angelegt | 14,0 | Hase 1,5 |

### Tätigkeiten der Vögel

`tier_vogel.gd`: `STEHEN` bis `FLATTERN`. Flug-Tempo ist je Art ein eigener Wert (`schlag`); der Weg je
Durchlauf ist so gewählt, dass Tempo mal Weg die Fluggeschwindigkeit ergibt (`Art.schritt`).

| Nr. | Name | Zeigt | Tempo (rad/s) | Geschwindigkeit |
| --- | --- | --- | --- | --- |
| 0 | stehen | Kopf ruckt, Schwanz wippt, schüttelt kurz das Gefieder | 2,0 | |
| 1 | picken | Rumpf kippt vor, Schnabel am Boden | 4,6 | |
| 2 | gehen | trippelt, Kopf nickt mit | 9,0 | etwa 0,3 m/s |
| 3 | fliegen | Flügelschlag, Beine angelegt | `schlag` der Art (Krähe 22) | Krähe 6, Rebhuhn 7, Adler 9 m/s |
| 4 | gleiten | Flügel gestreckt, leichtes Wiegen | 2,0 | `gleit` der Art (Adler 7,5 m/s) |
| 5 | flattern | rennt mit schlagenden Flügeln (Huhn, Hahn, Gans: ihre Flucht) | 20,0 | Huhn 1,7 m/s |
| 6 | schwimmen | liegt bis zum Bauch im Wasser, wiegt sich, paddelt | 2,4 | 0,35 m/s |

In der Luft setzt das Leben die Höhe selbst (`ort.y`), dazu Nicken und Schräglage über die Drehung des Tiers;
der Shader bewegt nur Flügel, Kopf, Schwanz und Beine.

### Tätigkeiten der Insekten

`tier_insekt.gd`: `SITZEN`, `FLIEGEN`, `SCHWEBEN`.

| Nr. | Name | Zeigt | Tempo (rad/s) | Geschwindigkeit |
| --- | --- | --- | --- | --- |
| 0 | sitzen | Flügel schlagen langsam auf und zu (Biene, Libelle: still) | 2,4 | |
| 1 | fliegen | Flügelschlag | `schlag` der Art (Schmetterling 14, Biene und Libelle 48) | Schmetterling 0,9, Biene 2,2, Libelle 3,5 m/s |
| 2 | schweben | wie fliegen, auf der Stelle | wie fliegen | |

Die Nummern sind fest (der Test prüft sie); neue kommen hinten an.

## Variante a: das Leben

Nimmt alles ab: Besetzen, Wandern im Revier, wechselnde Ruheposen, Überblenden, Schritte passend zum Weg,
Sichern und Fliehen. Zeichnet je Art ein MultiMesh, das von selbst wächst.

```gdscript
const TierLeben = preload("res://scripts/aufbau/inhalt/tiere/tier_leben.gd")
var leben := TierLeben.new()
leben.boden = func(x, z): return welt.ground(x, z)       # optional
leben.begehbar = func(x, z): return welt.frei(x, z)      # optional: keine Ziele in Häusern oder Bäumen
leben.wasser = func(x, z): return welt.teich(x, z)       # optional: dort schwimmen Ente, Erpel und Gans
add_child(leben)
leben.besiedle("wald", mitte, 14.0)                       # übliche Besetzung: wald, fels, wiese, korn, heide, hof, teich, bergwald, weiher
leben.rudel("reh", mitte, 8.0, 4)                         # oder gezielt: lebt und flieht zusammen
leben.schwarm("biene", blumenfleck, 2.5, 6)               # Insekten um einen Fleck
var id := leben.tier("fuchs", ort, 6.0)                   # ein einzelnes Tier mit Revier-Radius
leben.stoerer = orte_der_insulaner                        # Array aus Vector3, je Bild oder seltener
leben.scheuche(ort, 10.0)                                 # einmalig: ein Ruf, ein fallender Baum
leben.aufgescheucht.connect(func(id): ...)                # für Ton oder aufstiebendes Laub
```

So reagieren die Tiere:

- Störer näher als `scheu`: Flucht, weg vom Störer, höchstens bis zum 2,5-fachen Revier-Radius; dann dreht
  sich das Tier um und sichert.
- Störer näher als das 1,7-fache von `scheu`: sichern, Blick zum Störer.
- Ein Rudel flieht gemeinsam, mit bis zu einer halben Sekunde Verzögerung je Tier.
- Beute weicht Fuchs und Steinadler auf halbe Entfernung (`Art.RAEUBER`).
- Krähen und Rebhühner fliegen auf: steigen weg vom Störer, fliegen einen Bogen bis `flughoehe` und landen
  an einem ruhigen Platz im Revier. Hühner fliegen nicht, sie rennen flatternd.
- Der Steinadler lebt in der Luft: er kreist um sein Revier, schlägt nur ab und zu mit den Flügeln und lässt
  sich nicht aufscheuchen.
- Ente, Erpel und Gans schwimmen, sobald sie über Wasser stehen (`leben.wasser`), und gehen an Land wieder zu
  Fuß. Das Tier bleibt dabei auf der Höhe von `boden`; die Pose senkt es bis zum Bauch ab. `boden` gibt über
  dem Teich also die Wasserhöhe zurück.
- Insekten gaukeln von Rast zu Rast (sitzend am Boden oder schwebend) und weichen einem Störer nur ein Stück
  aus. Sie zählen nicht als aufgescheucht.
- `leben.ruhig = true` (Option „weniger Bewegung“): kein Wandern von selbst, nur die erste Ruhepose.

Einzelne Tiere steuern: `leben.gehe(id, ziel, eilig)`, `leben.spiele(id, "liegen")` hält eine Tätigkeit fest,
`leben.frei(id)` gibt das Tier zurück. Abfragen: `ort(id)`, `zustand(id)` (`ruhe`, `gang`, `wach`, `flucht`),
`taetigkeit(id)`, `art_von(id)`, `revier_mitte(id)`, `ids()`. `ort(id).y` ist bei fliegenden Tieren die Flughöhe.

Die Tiere weichen einander beim Wandern aus (kein Ziel, an dem schon eines steht), aber nicht unterwegs und
nicht Bäumen oder Häusern: dafür `begehbar` setzen.

## Vorschau und Test

```
godot --audio-driver Dummy --screen 1 --path . res://scenes/aufbau/demo_tiere.tscn
godot --audio-driver Dummy --screen 1 --path . res://scenes/aufbau/demo_tiere.tscn -- --bilder=<ordner>
godot --headless --audio-driver Dummy --path . -s res://scripts/aufbau/inhalt/tiere/tiere_test.gd
```

Die Vorschau zeigt je Lebensraum die übliche Besetzung; ein Insulaner geht seine Runde und scheucht das Wild
auf. Mit `--bilder` entstehen je Lebensraum zwei Bilder (in Ruhe, aufgescheucht), Nahaufnahmen der Kleinen
(`nah_*.png`), je Art ein Einzelbild von schräg vorn (`tier_<art>.png`, allein mit `--portraits`) und je Art ein
Bogen mit jeder Tätigkeit in sechs Phasen. Die Beschriftung steht immer als Streifen unter dem Bild.

## Neue Art, neue Tätigkeit

- Neue Art mit vorhandenem Körperbau: eine Zeile in `ARTEN` des Moduls (nur die Werte, die von `GRUND`
  abweichen), dazu ein Eintrag in `tier_art.gd` → `LEBENSRAUM` und ein Titel in der Vorschau.
- Neue Tätigkeit: im Modul hinten an `NAMEN` und `TEMPO` anhängen, Konstante vergeben, in `pose` einen Zweig
  schreiben. Die Textur backt sich beim Start neu.
- Neuer Körperbau: eigenes Modul mit `NAMEN`, `TEMPO`, `RUHE`, `GANG`, `FLUCHT`, `WACH`, `LUFT`, `ARTEN`, `art()`,
  `rig()`, `netz()`, `tempo()`, `schritt()`, `hoehe()`, `laenge()`; in `tier_art.gd` → `MODULE` eintragen.
