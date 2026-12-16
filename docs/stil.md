# Stilrichtlinie Inselvölker

Gilt für alle Grafik, UI und erzeugten Assets. Ziel: **mittelalterlich und gemütlich**, wie ein handgemachtes Brettspiel: eine Insel aus Feldern im offenen Meer, kein Tisch. Ausführliche Vorgaben (Kamera, Brett, Bewegung, Ton, Prüfliste) stehen im Designkonzept `docs/designkonzept.md`; bei Widerspruch gilt das Konzept.

## Grundsätze

- **Warm statt kühl.** Licht wie später Nachmittag bis früher Abend, warm; Schatten sind weich und braun, nicht schwarz oder blau.
- **Gedeckt und ernst statt grell (Mattis, 17.12.).** Natürliche, geerdete Töne, entsättigt; kein Neon, keine reinen Primärfarben. Akzentfarben sparsam.
- **Handgemacht statt glatt.** Leichte Unregelmäßigkeiten, sichtbare Kanten, Holzmaserung, Pergament. Nichts Glänzendes, kein Chrom, kein Glas außer bei Markierungen.
- **Etwas realistischer, ohne Konturen (Mattis, 17.12.).** Keine schwarzen Umrandungen mehr (weder an Figuren, Requisiten, Symbolen noch Chips). Weiches, natürliches Licht mit echten Schatten statt harter Toon-Stufen. Die Formen bleiben einfach und leicht übertrieben (dicke Dächer, große Türen), freundlich und lesbar, nicht fotorealistisch. Ersetzt den Comic-Look vom 16.12.
- **Lesbar vor schön.** Jede Landschaft und jeder Rohstoff ist an Form *und* Farbe erkennbar, auch ohne Farbsehen.

## Farbpalette

### Rahmen und UI (Holz und Pergament)

| Name | Wert | Einsatz |
| --- | --- | --- |
| Holz dunkel | `#24170f` | Panel-Hintergrund, Schatten |
| Holz | `#3b2718` | Panels, Buttons |
| Holz hell | `#5a3d26` | Hervorhebung, Rahmen innen |
| Brettrahmen | `#4e3624` | Rahmen um die Insel |
| Panelrand | `#8a6a3f` | Ränder |
| Pergament | `#f1e4c6` | Text auf Holz, Zahlenchips |
| Pergament matt | `#cdb991` | Nebentext |
| Gold | `#cfae62` | Auswahl, Fokus, wichtige Hinweise (sparsam) |
| Warnung | `#d98c63` | Fehler, fehlende Rohstoffe |
| Bestätigung | `#97b980` | möglich, erledigt |
| Tinte | `#1b120b` | Umrisse, Text auf Pergament |

Quelle im Code: `scripts/ui/ui_theme.gd`.

### Landschaften (Feldplatten)

| Landschaft | Grundfarbe | Oberfläche (Shader) | Requisit am Rand |
| --- | --- | --- | --- |
| Wald | `#2b4a2a` (tiefes Tannengrün, dunkelste Stufe) | dunkles Gras, Moosflecken | Leitmerkmal Tannen; Tanne groß/klein, Laubbaum, Holzstapel mit Stumpf und Axt |
| Hügel | `#86432c` (Terrakotta-Rotbraun, mittel) | Lehm mit Rissen | Leitmerkmal rauchender Brennofen; Ziegelstapel mit Schubkarre |
| Weide | `#9fbe6a` (helles Wiesengrün) | helles Gras, Blumentupfer | Leitmerkmal Schafe; Zaun mit Trog |
| Acker | `#cfa044` (warmes Weizengold) | Furchen in Reihen | Leitmerkmal Windmühle (Flügel im Code); Garben, Vogelscheuche |
| Gebirge | `#737c87` (kühles Schiefergrau, mittel) | Steinplatten | Leitmerkmal drei Felsmassive (im Code, `ROCK_PEAK`/`ROCK_PEAK_B`): unregelmäßige Grate und Facetten, Felsbänder in drei Grautönen, Schneereste in den Rinnen, Schneekappe mit welligem Rand (leicht bläulich); Geröll am Fuß, dunkle Nadelbäume an den unteren Hängen, zwei einfache graue Steinbrocken (keine Kristalle). Kein Stollen. |
| Wüste | `#a78c66` (Brett-Sand, dunkler warmer Sand), Flanke `#6f5a3e` | kräftige Dünenwellen mit hellen Kämmen | Leitmerkmal Felsbogen; Kaktusgruppe, Oase mit Palme |
| Meer | `#163f4a` (tiefes Petrol) draußen; Flachwasser ohne feste Farbe: klares Wasser über Sandgrund, Verlauf nach Tiefe (Beer-Lambert: Sand → Türkis → Grünblau → Petrol), keine Kante; Strand in Brett-Sand, fällt flach unter die Wasserlinie | Wellennormalen in drei Skalen, Himmelsspiegelung, Sonnenglitzern; gedämpfter Schaumsaum am Strand läuft auf und zieht zurück; nur feine, seltene Schaumkronen draußen | keins |

**Brett-Sand** `#a78c66` (`BOARD_SAND`): Fugen zwischen den Feldern, Inselrand (Strand) und Wüste in einem dunkleren, warmen Sandton, keine weißen Zwischenräume (Mattis, 16.12.). Hell bleiben nur Figurensockel (`#f2ead6`) und Zahlenchips, damit sie sich abheben.

Quelle im Code: `TERRAIN_COLORS` in `scripts/view/board_view.gd`, Muster in `assets/shaders/terrain.gdshader`.

### Rohstoffe

| Rohstoff | Farbe | Symbol (`assets/icons/`) |
| --- | --- | --- |
| Holz | `#3f6b37` | gestapelte Stämme (`res_wood.svg`) |
| Lehm | `#a35a3a` | Ziegelstapel (`res_brick.svg`) |
| Wolle | `#a9c083` | Wollknäuel (`res_wool.svg`) |
| Getreide | `#d8b96c` | Ähre (`res_grain.svg`) |
| Erz | `#7f868e` | einfacher grauer Stein: großer runder Brocken mit kleinem daneben, Risse, ohne Kristalle oder Glitzer (`res_ore.svg`). Unterscheidung: Lehm = eckige rote Ziegel, Wolle = weiße Wolke, Erz = runde graue Steine. |

Dasselbe Symbol überall: Handkarten, Rohstoffauswahl, auf dem Feld. Neue Stellen nutzen `Res.icon(r)`.

### Völker

| Volk | Farbe |
| --- | --- |
| Handelsliga | `#F6F1E3` (helles Elfenbein) |
| Bergvolk | `#76132F` (tiefes Weinrot) |
| Waldläufer | `#6C2A92` (tiefes Purpur) |
| Seefahrerbund | `#13519F` (tiefes Königsblau) |

Quelle: `data/balance.json`; Lobby, HUD und Brett nutzen dieselben Werte. Jedes Volk hat zusätzlich eine Form (Kreis, Dreieck, Raute, Quadrat) als Hilfe ohne Farbsehen; sie erscheint in der Lobby. Im HUD trägt das Porträt-Medaillon (Avatar bzw. Volkswappen) diese Aufgabe, auf dem Brett die Volksfarbe.

Regeln: Keine Volksfarbe in Rot/Orange (Lehm), Grün (Wald, Weide) oder Gelb (Acker). Die vier Farben unterscheiden sich auch in der Helligkeit (hell, mittel, dunkel), damit sie ohne Farbsehen trennbar bleiben. Gebäude und Straßen sind fast ganz in die Volksfarbe getaucht (`PIECE_TINT` 0,88 in `board_view.gd`; Fenster und Kanten bleiben als Helligkeit sichtbar) und stehen auf einem hellen Steinsockel mit weichem Schatten, damit sie sich vom Brett abheben.

### UI-Kit (Spiel-HUD, Dialoge, Menüs)

Ziel: wie ein fertiges Spiel, nicht wie ein Prototyp. Stimmung angelehnt an große Strategiespiele (verzierte Rahmen, runde Porträts, Plaketten mit Zahlen), umgesetzt in unserer Palette; nichts übernommen.

- **Rahmen:** dunkles Holz mit Messingkante (`BRASS #b08d4a`), Messing-Beschläge an den Ecken, weicher brauner Schatten (`UITheme.frame_box`, `draw_corner_studs`).
- **Plaketten:** Symbol + Zahl auf dunklem Holz, Messing- bzw. Goldrand (Siegpunkte) (`UITheme.plaque_box`).
- **Knöpfe:** normal, Hover/Fokus (Goldrand mit Schein), gedrückt, gesperrt; Hauptknopf in Messing (`UITheme.button_box`, `primary_box`).
- **Feste Knöpfe (feste Regel von Mattis):** „Knöpfe sollen sich nicht bewegen, schon gar nicht durchs Hovern.“ Alle Knöpfe, Leisten, Listen, Dialoge und Karten haben feste Größe und Lage.
  - Hover, Fokus und Druck ändern nur Farbe, Rand, Schein oder Helligkeit innerhalb der Fläche – nie Skalierung, Rahmenbreite mit Layout-Folgen oder Abstände. Kurzes Aufleuchten (`modulate`) statt Aufspringen.
  - Wechselnder Text steht in festen Zeilen: Beschriftungen mit `UITheme.fit_text` / `set_fit_text` (Schrift wird kleiner, sonst „…“); Hinweise in festen Platzhaltern (`UITheme.fixed_slot`) mit Höhe für den längsten möglichen Text (`UITheme.reserve_lines`); Zahlen-Plaketten mit fester Breite.
  - Listenzeilen haben feste Höhe (`UITheme.ROW_H`, `ROW_H_ICON`); Zeilen, die je nach Einstellung erscheinen, bekommen einen Platzhalter, damit die Tafel gleich groß bleibt. Etwas ausblenden, ohne dass Nachbarn rutschen: `modulate.a = 0` statt `visible = false`.
  - Basisknopf des UI-Kits ist `scripts/ui/wood_button.gd`: er erzwingt das (keine Skalierung, Text eingepasst).
  - Geprüft durch `tests/layout_test.tscn` (läuft in `run_tests`): Lage und Größe aller Bedienflächen vor/nach Hover, Fokuswechsel und Textänderung auf allen Bildschirmen – 0 px Abweichung.
- **Schrift-Hierarchie:** Überschrift Cinzel 30, Zwischenüberschrift Cinzel 22, Text 19, klein 16, Zahlen fett 22 (bei 720 Zeilen; `UITheme.FS_*`).
- **Bilder statt Text:** Aktionen als Symbole (`assets/ui/symbol_*.png`, Ausschnitte aus `aktionen_bogen.png`, `tools/cut_icons.gd`), Kosten als Rohstoffsymbole, Karten als gezeichnete Karten (`scripts/ui/game_card.gd`), einfache Zeichen im Code (`scripts/ui/symbol_icon.gd`).
- **Porträts:** rundes Medaillon (`scripts/ui/medallion.gd`). Austausch je Volk über `assets/ui/avatar_<volk-id>.png` (quadratisch, wird rund beschnitten); fehlt die Datei, steht das Volkswappen als Platzhalter darin.

## Materialien

- **Holz:** warmes Mittelbraun, Maserung angedeutet, matt. Tisch, Rahmen, Häfen, Figuren-Grundkörper.
- **Pergament:** helles Creme, leicht fleckig. Zahlenchips, Karten, Textflächen.
- **Bemalte Oberflächen:** gedeckte, entsättigte Farben (Modelle Sättigung 0,72–0,8 im Shader, Bild 0,96 bei Kontrast 1,16), keine Neonfarben, keine reinen Primärfarben.
- **Wasser:** einziges Material mit niedriger Rauheit (ca. 0,16, Schaum 0,75), sanft bewegt; empfängt keine Schatten (`assets/shaders/sea.gdshader`).
- **Licht:** früher Abend, Hauptlicht warm (`#ffd9ad`, 42° hoch) mit weichen Schatten, schwaches kühles Fülllicht, Umgebungslicht vom Himmel, ACES-Tonemapping. Kontrastreich (Mattis, 16.12.): Sonne 1,75 gegen Umgebungslicht 0,36, Weißpunkt 6, leichte Farbkorrektur statt Grauschleier; Figuren auf hellem Sockel mit deutlichem Bodenschatten. Figurenfarben werden im linearen Raum gegen das warme Licht ausgeglichen (`PIECE_LIGHT`, 1 / 0,86 / 0,7) und die Modelltextur vor dem Einfärben entsättigt, damit die Volksfarbe aus balance.json im Bild ankommt (Purpur nicht magenta). Glühen nur für Markierungen.
- **Messbarer Kontrast** (Test `test_palette_contrast`): Landschaften paarweise mindestens ΔE 25 (CIE-Lab) auseinander, Helligkeitsspanne mindestens 44 L* (Wald < Lehm < Gebirge < Wüste < Acker/Weide); Volksfarben mindestens ΔE 24 zu jeder Landschaft; Sandrand mindestens 30 L* heller als das Meer; Fugen, Rand und Wüste im Brett-Sand (höchstens 65 L*); Schaumlinie höchstens 80 L*; Figurensockel mindestens 25 L* heller als der Sand.
- **Keine Konturen, kein Toon:** Figuren und Requisiten nutzen weiches Standardlicht (`toon.gdshader`, `prop_toon.gdshader`, Namen historisch). Chips haben einen Holzrand statt eines schwarzen Rings, Auswahlringe einen halbdurchsichtigen Schatten.

## Formen

- **Felder:** spitz oben (Ecken bei -30°, 30°, 90° …), Platte aus dem Code, Kantenlänge 1. Die Mitte bleibt frei für den Zahlenchip.
- **Requisiten:** ein Leitmerkmal je Landschaft, das aus TV-Entfernung allein reicht, plus Nebenrequisiten. Stehen im hinteren und seitlichen Innenbereich (r ≤ 0,75), nie auf der Randzone und nie auf dem Chip. Ursprung unten mittig, ≤ 1.500 Flächen, Texturen ≤ 512 px, ein Material je Modell. Gleiche Requisiten als `MultiMeshInstance3D`. Im selben Stil wie die Figuren. Requisiten bleiben luftig (`PROP_SCALE` 1,35), damit die Felder groß wirken und Bauplätze frei bleiben.
- **Objekte:** Sturmwolke 0,70 E breit, Hafen = Holzsteg im Code (kein Boot): Laufsteg 0,88 E vom Ufer ins Meer, Querkopf 0,56 E breit mit hohen Pollern, Fass, Seilrolle und Wimpel in Rohstofffarbe; Holztafel-Schild mit „2:1“ + Symbol auf Pergament-Kreis bzw. „3:1 ?“, immer gleich groß im Bild, Bauwagen (Osterei) 0,34 E lang. Maße und Regeln: Designkonzept Abschnitt 5 und 8.
- **Figuren:** Gebäude wie in den Konzeptbildern aus Storyboard 2b, aber vereinfacht. Das ganze Modell in Volksfarbe, je Volk ein gut sichtbares Merkmal: Handelsliga Fachwerk mit braunem Dach und Marktstand, Bergvolk Stein mit Mineneingang und Burgturm, Waldläufer Blockhaus (Stadt mit schmalerer zweiter Etage und Jagdsitz), Seefahrerbund Fischerhaus mit Anker und Leuchtturm.
- **Symbole und Icons:** auf dem Brett ohne Umriss (3D-Symbole über den Gebäuden). In der Oberfläche (2D) dürfen Icons eine feine dunkle Linie behalten, damit sie auf Holz lesbar bleiben.

## Erzeugte Assets (Higgsfield)

Budget je Bereich: `docs/credit_plan.md`. Jede Generierung mit Bereich in `assets/credits_log.csv`.

- Vorgehen nach SPEC.md, Abschnitt „Assets mit Higgsfield“ und „Freigabe per Storyboard“. Die Freigabe ist ohne Ausnahme Pflicht. Einmalig und abgelaufen: In der Nacht 16./17.12. (bis 8:30) hatte Mattis ausdrücklich ohne Storyboard freigegeben; die Generierungen dieser Nacht stehen mit „Freikarte Nacht“ in `assets/credits_log.csv`.
- **3D (Standard ab 16.12.): Bild zu 3D.** Erst ein 2D-Konzeptbild (GPT Image 2.6, 1k, 1 Credit), nach Mattis’ OK daraus 3D mit Tripo H3.1 Image-to-3D, `face_limit` 1.500, PBR aus. Gilt für Figuren, neue Feld-Requisiten und Deko (siehe `docs/credit_plan.md`). Ein Einzelobjekt je Auftrag; mehrere Aufträge dürfen parallel laufen.
- Die ersten sechs Feld-Requisiten (deco_*) entstanden noch mit Tripo Text-to-3D. Ganze Feldplatten nie erzeugen lassen (Tripo macht daraus Ringe oder stellt sie hochkant), die Platte kommt aus dem Code.
- **Bewährter Bild-Prompt (Requisiten und Objekte):** wie der Figuren-Prompt, aber „Simple cartoon-style prop …, few details, …, no text, no logo, no base plate“ und danach „Prop: …“.
- **Bewährter Bild-Prompt (Figuren):** „Simple cartoon-style game piece for a cozy medieval board game, toon shading, bold dark outlines, bright flat colours, slightly exaggerated chunky proportions, very few details, single object, three-quarter view from above, plain light cream background, no text, no base plate“. Straßen ausdrücklich als „short straight flat road segment, long narrow rectangle lying flat“ beschreiben.
- **Bewährter Prompt-Anfang (Text-to-3D, alt):** „Small low-poly board game prop, … , matte hand-painted colors, single object, no background“. Negativ: „hexagon tile, plate, frame, text, letters, logo, photorealistic, raw wood color“.
- „Painted wooden toy“ vermeiden: Tripo liest das als rohes Holz und färbt alles orange-braun.
- Nach dem Herunterladen mit `tools/normalize_glb.gd` auf Größe und Ursprung bringen, dann unter `assets/models/` ablegen. Siedlung Breite 0,27, Stadt 0,45, Straße `0.62x0.2` (längs +X), Vorderseite nach +Z. Das Werkzeug verkleinert eingebettete Texturen dabei auf höchstens 512 × 512 (`MAX_TEX`); größere Texturen kosten nur Speicher, weil Figuren im Bild nur ca. 30–80 px groß sind.
- Jede Generierung in `assets/credits_log.csv` eintragen.
