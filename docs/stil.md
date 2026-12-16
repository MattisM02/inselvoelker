# Stilrichtlinie Inselvölker

Gilt für alle Grafik, UI und erzeugten Assets. Ziel: **mittelalterlich und gemütlich**, wie ein handgemachtes Brettspiel: eine Insel aus Feldern im offenen Meer, kein Tisch. Ausführliche Vorgaben (Kamera, Brett, Bewegung, Ton, Prüfliste) stehen im Designkonzept `docs/designkonzept.md`; bei Widerspruch gilt das Konzept.

## Grundsätze

- **Warm statt kühl.** Licht wie später Nachmittag, warm; Schatten sind braun, nicht schwarz oder blau.
- **Handgemacht statt glatt.** Leichte Unregelmäßigkeiten, sichtbare Kanten, Holzmaserung, Pergament. Nichts Glänzendes, kein Chrom, kein Glas außer bei Markierungen.
- **Comicartig, simpel (Mattis, 16.12.).** Toon-Look: klare dunkle Konturen, kräftige flache Farben in 2–3 Lichtstufen, leicht übertriebene Proportionen (dicke Dächer, große Türen), wenig Details. Matt, bemaltes Holz statt rohes Holz. Der blockige Kurs vom 16.12. ist aufgehoben.
- **Lesbar vor schön.** Jede Landschaft und jeder Rohstoff ist an Form *und* Farbe erkennbar, auch ohne Farbsehen.

## Farbpalette

### Rahmen und UI (Holz und Pergament)

| Name | Wert | Einsatz |
| --- | --- | --- |
| Holz dunkel | `#24170f` | Panel-Hintergrund, Schatten |
| Holz | `#3b2718` | Panels, Buttons |
| Holz hell | `#5a3d26` | Hervorhebung, Rahmen innen |
| Brettrahmen | `#5b3a22` | Rahmen um die Insel |
| Panelrand | `#8a6a3f` | Ränder |
| Pergament | `#f1e4c6` | Text auf Holz, Zahlenchips |
| Pergament matt | `#cdb991` | Nebentext |
| Gold | `#e9c46a` | Auswahl, Fokus, wichtige Hinweise |
| Tinte | `#1b120b` | Umrisse, Text auf Pergament |

Quelle im Code: `scripts/ui/ui_theme.gd`.

### Landschaften (Feldplatten)

| Landschaft | Grundfarbe | Oberfläche (Shader) | Requisit am Rand |
| --- | --- | --- | --- |
| Wald | `#2e6b34` | dunkles Gras, Moosflecken | Leitmerkmal Tannen; Tanne groß/klein, Laubbaum, Holzstapel mit Stumpf und Axt |
| Hügel | `#c4602f` | Lehm mit Rissen | Leitmerkmal rauchender Brennofen; Ziegelstapel mit Schubkarre |
| Weide | `#93c95a` | helles Gras, Blumentupfer | Leitmerkmal Schafe; Zaun mit Trog |
| Acker | `#e3b93e` | Furchen in Reihen | Leitmerkmal Windmühle (Flügel im Code); Garben, Vogelscheuche |
| Gebirge | `#8a8f96` | Steinplatten | Leitmerkmal Mineneingang mit Lore; Erzkristalle |
| Wüste | `#dcc58e` | Dünenwellen | Leitmerkmal Felsbogen; Kaktusgruppe, Oase mit Palme |
| Meer | `#2f78b8` | bewegte Wellen, helle Kämme | keins |

Quelle im Code: `TERRAIN_COLORS` in `scripts/view/board_view.gd`, Muster in `assets/shaders/terrain.gdshader`.

### Rohstoffe

| Rohstoff | Farbe | Symbol (`assets/icons/`) |
| --- | --- | --- |
| Holz | `#2f7d32` | gestapelte Stämme (`res_wood.svg`) |
| Lehm | `#c0612b` | Ziegelstapel (`res_brick.svg`) |
| Wolle | `#9ccc65` | Wollknäuel (`res_wool.svg`) |
| Getreide | `#e8c547` | Ähre (`res_grain.svg`) |
| Erz | `#7d8590` | Gesteinsbrocken mit Kristallen (`res_ore.svg`) |

Dasselbe Symbol überall: Handkarten, Rohstoffauswahl, auf dem Feld. Neue Stellen nutzen `Res.icon(r)`.

### Völker

| Volk | Farbe |
| --- | --- |
| Handelsliga | `#ECE6D6` (Elfenbein) |
| Bergvolk | `#C4372E` (Rot) |
| Waldläufer | `#E8862A` (Orange) |
| Seefahrerbund | `#2F68C8` (Blau) |

Quelle: `data/balance.json`. Jedes Volk hat zusätzlich eine Form (Kreis, Dreieck, Raute, Quadrat).

## Materialien

- **Holz:** warmes Mittelbraun, Maserung angedeutet, matt. Tisch, Rahmen, Häfen, Figuren-Grundkörper.
- **Pergament:** helles Creme, leicht fleckig. Zahlenchips, Karten, Textflächen.
- **Bemalte Oberflächen:** satte, leicht entsättigte Farben, keine Neonfarben, keine reinen Primärfarben.
- **Wasser:** einziges Material mit niedriger Rauheit (ca. 0,45), sanft bewegt.
- **Licht:** später Nachmittag, Hauptlicht warm (`#fff1dc`), schwaches kühles Fülllicht, Umgebungslicht warm (`#ffe2c0`). Glühen nur für Markierungen.
- **Kontur und Toon:** eine Konturfarbe `#2b1d12` (`outline.gdshader`), Breite Figuren 0,014, Requisiten 0,010, Chips 0,008. Toon-Stufen Figuren und Requisiten 3, Gelände 2; `shadow_floor` 0,50.

## Formen

- **Felder:** spitz oben (Ecken bei -30°, 30°, 90° …), Platte aus dem Code, Kantenlänge 1. Die Mitte bleibt frei für den Zahlenchip.
- **Requisiten:** ein Leitmerkmal je Landschaft, das aus TV-Entfernung allein reicht, plus Nebenrequisiten. Stehen im hinteren und seitlichen Innenbereich (r ≤ 0,75), nie auf der Randzone und nie auf dem Chip. Ursprung unten mittig, ≤ 1.500 Flächen, Texturen ≤ 512 px, ein Material je Modell. Gleiche Requisiten als `MultiMeshInstance3D`. Im selben Comic-Stil wie die Figuren.
- **Objekte:** Sturmwolke 0,70 E breit, Hafensteg 0,60 E mit Boot, Bauwagen (Osterei) 0,34 E lang. Maße und Regeln: Designkonzept Abschnitt 5 und 8.
- **Figuren:** Gebäude wie in den Konzeptbildern aus Storyboard 2b, aber comicartig vereinfacht. Große Flächen in Volksfarbe, je Volk ein gut sichtbares Merkmal: Handelsliga Fachwerk mit braunem Dach und Marktstand, Bergvolk Stein mit Mineneingang und Burgturm, Waldläufer Blockhaus (Stadt mit schmalerer zweiter Etage und Jagdsitz), Seefahrerbund Fischerhaus mit Anker und Leuchtturm.
- **Symbole und Icons:** dicke dunkle Umrisslinie (`#2b1d12`, ca. 3 px bei 64 px), flache Füllungen, 1–2 Lichtakzente, kein Verlauf.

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
