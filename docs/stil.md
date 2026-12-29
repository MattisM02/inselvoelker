# Stilrichtlinie Inselvölker

Gilt für alle Grafik und erzeugten Assets der Spielwelt (3D). Die Oberfläche (2D) folgt seit dem 23.12.2026 dem Stil „Kartentisch“ in `DESIGN.md` (Wurzel): dunkles Papier mit Goldlinien, Pergament mit Tusche, Cinzel und Alegreya, gestochene Münzen, Wappenschilde; bei Widerspruch zur Oberfläche gilt `DESIGN.md`. Die Regel „Low Poly + warmes Licht“ gilt unverändert für die 3D-Welt. Ziel: **mittelalterlich und gemütlich**, wie ein handgemachtes Brettspiel: eine Insel aus Feldern im offenen Meer, kein Tisch. Ausführliche Vorgaben (Kamera, Brett, Bewegung, Ton, Prüfliste) stehen im Designkonzept `docs/designkonzept.md`; bei Widerspruch gilt das Konzept, außer beim Look: Stil (Low Poly), Licht, Farben, Wasser und Schattierung stehen hier; die älteren Angaben im Konzept (Comic mit Kontur, Wasser und Licht in Abschnitt 1 und 2) sind dadurch überholt.

## Grundsätze

- **Low Poly + warmes Licht + Pastell (Mattis, 16.12., gewählt aus dem Prototyp lowpoly).** Grundform Low-Poly: sichtbare Facetten (eine Normale je Fläche) an Gelände, Figuren, Bäumen, Bergen, Felsen und Wasser, klare einfache Geometrie, Figuren wie bemaltes Holz. Dazu Licht und Stimmung einer tief stehenden Sonne: warm, weiche Schatten, Pastell-Palette leicht entsättigt, ein Hauch Dunst. Wenig Kleinkram: nur wenige facettierte Büsche, keine ausgefransten Ränder, keine Tiefenunschärfe.
- **Warm statt kühl.** Licht wie später Nachmittag bis früher Abend, warm; Schatten sind weich und braun, nicht schwarz oder blau.
- **Gedeckt und ernst statt grell (Mattis, 17.12.).** Natürliche, geerdete Töne, entsättigt; kein Neon, keine reinen Primärfarben. Akzentfarben sparsam.
- **Handgemacht statt glatt.** Leichte Unregelmäßigkeiten, sichtbare Kanten, Holzmaserung in der Welt, Papierkorn und Pergament in der Oberfläche. Nichts Glänzendes, kein Chrom, kein Glas außer bei Markierungen.
- **Ohne Konturen (Mattis, 17.12.).** Keine schwarzen Umrandungen (weder an Figuren, Requisiten, Symbolen noch Chips). Weiches Licht mit echten Schatten statt harter Toon-Stufen. Die Formen bleiben einfach und leicht übertrieben (dicke Dächer, große Türen), freundlich und lesbar, nicht fotorealistisch.
- **Lesbar vor schön.** Jede Landschaft und jeder Rohstoff ist an Form *und* Farbe erkennbar, auch ohne Farbsehen.

## Farbpalette

### Rahmen und UI (Kartentisch)

Die Palette der Oberfläche steht vollständig in `DESIGN.md`, Abschnitt „Colors“, und als Konstanten in `scripts/ui/ui_theme.gd`. Kurz:

| Name | Wert | Einsatz |
| --- | --- | --- |
| Nachtpapier | `#30261a` / `#221a11` | Tafeln (Mitte / Rand) |
| Tinte | `#1b150e` | Kopf- und Fußband, Menügrund |
| Leder | `#40331f` | Feld in der Tafel, neutraler Knopf |
| Altgold / Goldlicht / Goldschatten | `#c9a45c` / `#ecd08f` / `#8f7340` | Linien und Marken / Zahlen, Gewähltes, Titel / leise Linien |
| Blattgold | `#e0bf78` | Fläche der einen Hauptaktion |
| Pergament hell / Leinen | `#f1e6c8` / `#c4b494` | Text / Nebentext auf dunkel |
| Pergament, Tusche, Sepia | `#f3e9cd`, `#2a1f14`, `#4a3826` | Lesefläche, Text und Nebentext darauf |
| Moos / Siegellack | `#4a5e32` / `#923827` | Bestätigen / Abbrechen, Gefahr |
| Brettrahmen | `#4e3624` | Rahmen um die Insel (3D) |

### Landschaften (Feldplatten)

| Landschaft | Grundfarbe | Oberfläche (Shader) | Requisit am Rand |
| --- | --- | --- | --- |
| Wald | `#4c6538` (Moosgrün, dunkelste Stufe) | dunkles Gras, Moosflecken | Leitmerkmal Tannen; Tanne groß/klein, Laubbaum, Holzstapel mit Stumpf und Axt |
| Hügel | `#ad6d57` (gedämpftes Ziegelrot, mittel) | Lehm mit Rissen | Leitmerkmal rauchender Brennofen; Ziegelstapel mit Schubkarre |
| Weide | `#90a967` (helles Wiesengrün) | helles Gras, kleine runde Wiesenblumen in Creme und Rosa in lockeren Gruppen (`bloom_*` in `terrain.gdshader`) | Leitmerkmal Schafe; Zaun mit Trog; wenige facettierte Büsche |
| Acker | `#edce83` (weiches Weizengold) | Furchen in Reihen | Leitmerkmal Windmühle (Flügel im Code); Garben, Vogelscheuche |
| Gebirge | `#908f8a` (weiches Steingrau, mittel) | Steinplatten | Leitmerkmal drei Felsmassive (im Code, `ROCK_PEAK`/`ROCK_PEAK_B`): unregelmäßige Grate und Facetten, Felsbänder in drei Grautönen, Schneereste in den Rinnen, Schneekappe mit welligem Rand (leicht bläulich); Geröll am Fuß, dunkle Nadelbäume an den unteren Hängen, zwei einfache graue Steinbrocken (keine Kristalle). Kein Stollen. |
| Wüste | `#f8e3bc` (Sandbeige, hellste Stufe), Flanke `#6f5a3e` | kräftige Dünenwellen mit hellen Kämmen | Leitmerkmal Felsbogen; Kaktusgruppe, Oase mit Palme |
| Meer | klares, ruhiges Türkis (`#62bab5` flach, `#2e7d88` tief); Flachwasser ohne feste Farbe: klares Wasser über Sandgrund, Verlauf nach Tiefe (Beer-Lambert, wenig Absorption), keine Kante; Strand in Brett-Sand, fällt flach unter die Wasserlinie | sanfte, facettierte Wellen (Normale je Fläche des Wellengitters), Himmelsspiegelung, weicher Glanz; wenig heller Schaum am Strand | keins |

**Brett-Sand** `#cdb994` (`BOARD_SAND`): Fugen zwischen den Feldern und Inselrand (Strand) in einem warmen Sandbeige, keine weißen Zwischenräume (Mattis, 16.12.). Die Wüste ist etwas heller. Hell bleiben nur Figurensockel (`#f2ead6`) und Zahlenchips, damit sie sich abheben.

Quelle im Code: `TERRAIN_COLORS` und `BUSH_COLORS` in `scripts/view/board_view.gd`, Muster, Facetten und Kontaktschatten in `assets/shaders/terrain.gdshader`.

### Rohstoffe

| Rohstoff | Farbe | Symbol (`assets/icons/`) |
| --- | --- | --- |
| Holz | `#3f6b37` | drei liegende Stämme mit dunkler Rinde und runden Jahresringen, Blatt (`res_wood.svg`) |
| Lehm | `#a35a3a` | drei Ziegel, zwei unten, einer oben (`res_brick.svg`) |
| Wolle | `#a9c083` | Wollknäuel mit Fadenlagen und losem Faden (`res_wool.svg`) |
| Getreide | `#d8b96c` | Ähre mit Kornpaaren (`res_grain.svg`) |
| Erz | `#7f868e` | facettierter grauer Steinbrocken mit kleinem Stein daneben, ohne Kristalle oder Glitzer (`res_ore.svg`). Unterscheidung: Lehm = eckige rote Ziegel, Wolle = cremefarbenes Knäuel mit Faden, Erz = graue Steine. |

Dasselbe Symbol überall: Handkarten, Rohstoffauswahl, Leiste, Kosten, auf dem Feld und im Flug. Neue Stellen nutzen `Res.icon(r)` – die gestochene Münze des Kartentischs (`assets/icons/res_*.svg`, erzeugt aus `KtArt.COINS` mit `tools/kt_assets.gd`). Andere Rohstoffbilder gibt es nicht mehr (die Low-Poly-Karten und -Münzen `assets/cards/res_*.webp`/`coin_*.webp` sind seit 23.12. entfernt; Test `test_one_coin_source`). Fliegende Münzen zeigen genau die Fassung ihres Ziels und werden dort nahtlos zum Symbol: Sie warten in Symbolgröße dicht daneben, gleiten deckungsgleich hinein, liegen ein Bild lang genau darauf – im nächsten Bild übernimmt das Symbol, pulsiert und die Zahl springt (`coin_flight.gd`: `sink`, `pulse`, `landed`). Im Bild der Übergabe ändert sich kein Bildpunkt des Münzbilds; umgekehrt hebt eine abgegebene Münze genauso aus ihrem Symbol ab. Dafür gilt: Symbol und fliegende Münze zeichnen dasselbe Bild auf dieselbe Art (`ResCoin.draw_face`, nicht vorgebacken), Anker kommen aus `PixelXform.drawn` (Godot rückt ungedrehte Controls beim Zeichnen auf ganze Einheiten – `scripts/ui/pixel_xform.gd`), und der Lichtring der Anzeige liegt ganz außerhalb des Münzbilds. Unter etwa 32 px zeichnet `Res.icon` von selbst die vereinfachte Fassung `res_<key>_klein.svg` (wenige Flächen, klare Silhouette); Schilder auf dem Brett nehmen sie direkt (`Res.icon_small`).

### Völker

| Volk | Farbe |
| --- | --- |
| Handelsliga | `#E07A2E` (warmes Kupferorange; bis 22.12. Elfenbein, auf dem Brett zu schwer zu erkennen) |
| Bergvolk | `#76132F` (tiefes Weinrot) |
| Waldläufer | `#FFAEC9` (Paint-Rosa, Mattis 24.12.; bis 24.12. `#6C2A92` tiefes Purpur) |
| Seefahrerbund | `#2F62AE` (dunkles Königsblau, 24.12.; vorher `#6AA3E0`: neben dem Waldläufer-Rosa bei Rotschwäche auf dem Brett nur ΔE 9, jetzt ≥ 22; die Helligkeit trennt beide) |

Quelle: `data/balance.json`; Lobby, HUD und Brett nutzen dieselben Werte. Ausnahme: `board_color` (nur Waldläufer, `#FEABD8`) färbt die 3D-Figuren, weil Licht und Dämpfung das helle Rosa auf dem Brett sonst auf ein Drittel der Buntheit drücken (gemessen Lab-Buntheit 16 statt 33). Sie ist so hell wie die Volksfarbe und etwas kühler (Lab-Buntheit 38): Das dunklere `#F88AB0` lag bei Blauschwäche im Spielbild nur ΔE 13–21 von der Handelsliga, `#FEABD8` liegt bei allen drei Sehschwächen bei mindestens ΔE 23 zu jedem Volk (24.12., `tools/farbschwaeche.py`, Test `test_people_colors_cvd`). Am knappsten bleibt bei Rotschwäche Rosa zum Seefahrer-Blau (Siedlung im Archipel ΔE 23; Mattis wählte das Rosa am 24.12.); Raute und Quadrat trennen die beiden zusätzlich. Jedes Volk hat zusätzlich eine Form (Kreis, Dreieck, Raute, Quadrat) als Hilfe ohne Farbsehen; sie erscheint in der Lobby. Im HUD trägt das Porträt-Medaillon (Avatar bzw. Volkswappen) diese Aufgabe, auf dem Brett Volksfarbe plus Form über jeder Figur (Option „Volkssymbole auf Figuren“, Standard an).

Regeln: Keine Volksfarbe in Ziegelrot (Lehm), Grün (Wald, Weide) oder Gelb (Acker); das kräftige Kupferorange der Handelsliga (Mattis, 22.12.) liegt mindestens ΔE 30 von Lehm und Hügel entfernt und ist die am besten trennbare gedeckte Farbe zu den anderen drei Völkern, allen Feldern und dem Meer, auch bei Farbsehschwäche. Die Farben unterscheiden sich auch in der Helligkeit; auch bei simulierter Farbsehschwäche (Rot, Grün, Blau; Machado 2009, voll ausgeprägt) bleiben sie paarweise mindestens ΔE 20 auseinander (Test `test_people_colors_cvd`; im Spielbild unter warmem Licht sind es noch ΔE 15, deshalb zusätzlich die Formen). Deshalb ist das Königsblau hell und das Purpur tief: Beide dunkel lagen bei Rot-Grün-Schwäche nur ΔE 8 auseinander. Das Wappenfeld trägt die Volksfarbe (Waldläufer: Purpur). An Gebäuden und Straßen tragen nur Dach, Fahne und Belag die Volksfarbe (siehe „Figuren“); Gebäude stehen auf einem hellen Steinsockel mit weichem Schatten, damit sie sich vom Brett abheben.

### UI-Kit (Spiel-HUD, Dialoge, Menüs)

Ziel: wie ein fertiges Spiel, nicht wie ein Prototyp. Stimmung angelehnt an große Strategiespiele (verzierte Rahmen, runde Porträts, Plaketten mit Zahlen), umgesetzt in unserer Palette; nichts übernommen.

- **Rahmen:** dunkles Papier mit Doppellinie in Gold und eingezogenen Ecken, weicher warmer Schatten; als Vektor gezeichnet (`scripts/ui/kt_box.gd`, Vorlagen `UITheme.KT`, `UITheme.kt`, `frame_box`). Keine Nieten.
- **Plaketten:** dunkle Platte mit Rand in Goldlicht, Schild oder Symbol links, Versalien (`UITheme.kt("plakette")`, klein `plaque_box`).
- **Knöpfe:** vier Rollen (Neutral, Hauptaktion in Blattgold, Bestätigen in Moos, Abbrechen in Siegellack) und fünf Zustände (normal, Maus darüber, gewählt, gedrückt, gesperrt mit Schloss) (`UITheme.button_box`, `primary_box`, `wood_button.gd`). Gewählt heißt: zweite Außenlinie in Goldlicht, Rauten, Schein. Knöpfe und Plaketten sind geprägt (Licht von oben, dunklerer Fuß, `KtBox.emboss`), unter der Maus liegt ein Hauch Schein; beides ändert weder Lage noch Größe. Tooltips sind kleine Plaketten (`UITheme.tooltip_box`). Die Zeile, die eine Tafel abschließt („Weiter“), sieht auch ungewählt wie ein Knopf aus (`UITheme.row_button_box`).
- **Feste Knöpfe (feste Regel von Mattis):** „Knöpfe sollen sich nicht bewegen, schon gar nicht durchs Hovern.“ Alle Knöpfe, Leisten, Listen, Dialoge und Karten haben feste Größe und Lage.
  - Hover, Fokus und Druck ändern nur Farbe, Linien, Schein oder Helligkeit – nie Skalierung, Rahmenbreite mit Layout-Folgen oder Abstände; auch die Schrift steht still. Die Linien des gewählten Zustands liegen außerhalb der Fläche, ohne das Layout zu ändern. Kurzes Aufleuchten (`modulate`) statt Aufspringen.
  - Kleinste Schrift: 16 Punkt bei 720 Zeilen (`UITheme.MIN_FONT`), damit man vom Sofa aus 3 m alles liest. Die Rohstoffzahlen neben den Spielertafeln (`res_strip.gd`) stehen in 20 Punkt; eine Null zeigt nur die graue Münze, keine Ziffer.
  - Protokoll-Band (`hud.gd`, `_render_log`): nie „…“. Text bricht um; Erträge stehen als Bildzeile (`log_tally.gd`: Wappen, Menge, Symbol), dafür gibt der Aufrufer `add_log` die Zahlen mit (`tally`). Der Verlauf zeigt weiter den ganzen Satz.
  - Wechselnder Text steht in festen Zeilen: Beschriftungen mit `UITheme.fit_text` / `set_fit_text` (Schrift wird kleiner, sonst „…“); Hinweise in festen Platzhaltern (`UITheme.fixed_slot`) mit Höhe für den längsten möglichen Text (`UITheme.reserve_lines`); Zahlen-Plaketten mit fester Breite.
  - Listenzeilen haben feste Höhe (`UITheme.ROW_H`, `ROW_H_ICON`); Zeilen, die je nach Einstellung erscheinen, bekommen einen Platzhalter, damit die Tafel gleich groß bleibt. Etwas ausblenden, ohne dass Nachbarn rutschen: `modulate.a = 0` statt `visible = false`.
  - Basisknopf des UI-Kits ist `scripts/ui/wood_button.gd`: er erzwingt das (keine Skalierung, Text eingepasst).
  - Geprüft durch `tests/layout_test.tscn` (läuft in `run_tests`): Lage und Größe aller Bedienflächen vor/nach Hover, Fokuswechsel und Textänderung auf allen Bildschirmen – 0 px Abweichung.
  - **Text im Rahmen (Mattis 26.12.):** Kein Text ragt über Rahmen, innere Linie, eingezogene Ecke, Knopf oder ein anderes Element. Im Aufbau zeichnen dafür `_txt`/`_lines`/`_small_costs` (`d_hud.gd`) mit fester Breite über `UITheme.fit_draw`; geprüft durch die Reihe `dorf_text` und die Layout-Matrix.
  - Aussehen und Layout aller Bildschirme: Golden-Bilder (`tests/golden_test.tscn`) und Layout-Matrix (`tools/layout_matrix.py`: abgeschnitten, Überdeckung, Mindestgröße, Fokus über Sprachen, UI-/Schriftgrößen und Auflösungen), siehe `docs/bildpruefung.md`.
- **Design-System (23.12.):** Alle Werte der Oberfläche stehen in `DESIGN.md` (Wurzel) und als Konstanten in `scripts/ui/ui_theme.gd`: Farben, sieben Schriftgrößen, eingezogene Ecken 3/5/6/7/13/17, Linien 1,1/1,3/1,7, Abstände, drei Dauern, Tastenhinweise. Neue Werte kommen zuerst dorthin; `test_design_tokens` meldet Zahlen und `Color("#…")` in Oberflächen-Dateien.
- **Schrift-Hierarchie:** Titel 46, Display 36, Überschrift 30, groß 26, Zwischenüberschrift und Zahlen 22, Text 19, klein 16 (bei 720 Zeilen; `UITheme.fs(UITheme.FS_*)`). Tastenhinweise: Tastenbild 26 mit Text 19, auf Vollbild-Tafeln Bild 30, in engen Tafeln im Spiel Bild 22 mit Text 16.
- **Bilder statt Text:** Aktionen als Symbole (`assets/ui/symbol_*.png`, Ausschnitte aus `aktionen_bogen.png`, `tools/cut_icons.gd`), Kosten als Rohstoffsymbole, Karten als gezeichnete Karten (`scripts/ui/game_card.gd`), einfache Zeichen im Code (`scripts/ui/symbol_icon.gd`).
- **Ereignisse statt Kästen (Mattis 18.12.):** Meldungen, Hinweise, Titelwechsel, Sturm, ausgespielte Karten und Fähigkeiten erscheinen als Plakette (`scripts/ui/event_ribbon.gd`, seit dem Kartentisch statt des Stoffbands): dunkle Platte mit Doppellinie und eingezogenen Ecken, runde Scheibe mit Goldring und Wappenschild oder Symbol, Titel in Cinzel mit weichem Schatten, darunter eine Leiste mit dem Kurztext (nicht bei Volksfähigkeiten: dort nur Wappen, Spieler und Name, dazu ein eigener Ton, Mattis 19.12.). Entrollt sich mit leichtem Überschwingen, Glanz und Funken; „Bewegung reduzieren“ blendet nur. Tafeln (Ertrag, Sturm) tragen das Band als Kopf über einer randlosen Holzfläche. Die feste Aufforderungszeile oben gibt es nicht mehr; nötige Hinweise (Aufbau, Sturm versetzen, Abwerfen) kommen kurz als kleines Band (`hud.cue`).
- **Hand und Leiste:** freie Kartenplätze der Hand als gestrichelte Umrisse (`scripts/ui/card_slot.gd`); die Aktionsleiste zeigt nur Knöpfe (mittig, ohne Textzeile), Name und Sperrgrund stehen im Tooltip.
- **Porträts:** rundes Medaillon (`scripts/ui/medallion.gd`). Austausch je Volk über `assets/ui/avatar_<volk-id>.png` (quadratisch, wird rund beschnitten); fehlt die Datei, steht das Volkswappen als Platzhalter darin.

### Gemeinsame Bausteine (klassisches Spiel und Archipel)

Beide Spiele sind ein Spiel: gleiche Bausteine am gleichen Ort mit gleichem Verhalten, nur die Regeln und die Aktionsleiste unterscheiden sich. Die Bausteine liegen in `scripts/ui` und `scripts/view`; der Archipel-Modus hängt sie über `scripts/archipel/a_base_hud.gd` ein (erbt von `hud.gd`, überschreibt nur, was auf den Tafeln steht). Neues für beide Spiele kommt dorthin, nicht in `a_hud.gd`.

| Baustein | Datei | Ort und Verhalten |
| --- | --- | --- |
| Spielertafeln | `hud.gd` (`_player_tile`, `_tile_body`) | links oben; Porträt, Rahmen, Zug-Hervorhebung, Plaketten. Archipel: Monument-Stufen, Seewege (jeder mit einem Schiff, darum keine eigene Schiffe-Plakette), Bauaktionen; daneben Rohstoffe und Waren (`res_strip.gd`). |
| Protokoll und Verlauf | `hud.gd` (`add_log`, `open_history`) | oben rechts, ohne Fußzeile; V, Klick oder Pausemenü öffnen den Verlauf. Texte des Archipels: `a_log.gd`. |
| Volkskarte | `volk_card.gd`, `volk_card_host.gd` | Mitte, über allem außer der Pause; K / rechter Stickdruck / Maus über der eigenen Tafel; Werte nur aus den Daten, Plus grün, Minus rot, Stufen als Punkte. Auch in der Lobby (Völker-Tafel). |
| Meldungen und Hinweise | `event_ribbon.gd` über `hud.toast`, `hud.cue`, `a_base_hud.banner` | Stoffband unten mittig, Hinweis oben, großes Ereignis-Band (7, Monument-Stufe). Keine stehende Zeile. |
| Würfel | `board_view.gd`, `hud.show_dice_call` | Aufforderung an den schwebenden Würfeln, kein Schild mit der Summe an den Würfeln (Mattis 20.12.2026), Ruheplatz links unter den Tafeln (`Hud.DICE_REST`), den ganzen Zug über. |
| Flug der Rohstoffe | `coin_flight.gd` (Bahn), `fx.gd` (klassisch, fester Vorrat an Münzen), `a_hud.pop` (Archipel) | Eine Bewegung für beide Spiele: Münze ploppt am Feld auf, fliegt im Bogen ohne Ruck an Start und Ziel (Tempo ∝ k²·(1−k)³), mit Schatten und leichter Neigung; landet in Symbolgröße dicht neben dem Symbol der Anzeige, ruht dort kurz (A-19), gleitet dann weich und deckungsgleich hinein – im Bild danach übernimmt das Symbol, die Zahl zählt mit einem Hüpfer hoch, dazu ein leiser Ton, der bei mehreren Münzen ansteigt. Mehrere Münzen am selben Ziel warten als flacher Stapel (höchstens drei versetzt) und gehen einzeln auf. Abgegebene Münzen (Bank, Handel, Kosten, Diebstahl) starten deckungsgleich auf ihrem Symbol. Start und Ziel werden jedes Bild neu gefragt (Kamera darf schwenken). Das Spieltempo kürzt Warten und Ruhen, den Flug selbst nie unter 0,27 s. Messen: `tools/rohstoff_flug_video.gd` + `tools/rohstoff_flug_messung.py`. Naht der Übergabe in Bildpunkten: `tools/muenze_nahtlos_messung.gd` (mit Fenster; klassisch und `--mode=archipel`, Größen, UI-Größe, Tempo) – muss mit 0 Fehlern enden; die Geometrie dazu prüft `test_coin_becomes_symbol`. |
| Zugwechsel | `bot_stage.turn_band`, `hud.show_overlay` | Computer: Farbband quer übers Bild. Mehrere Menschen: Abdeckbild mit Porträt, A deckt auf. Glocke bzw. Klacken. |
| Sturm | Band „Sturm! Eine 7“, Hinweis-Band, `board_view.glide_to` | Versetzt ein Computer den Sturm außerhalb des Bilds, fährt die Kamera weich hin und genau zurück. |
| Ertrag | `gain_shelf.gd`, `gain_sign.gd` | Schilder neben den Spielertafeln, gleiche Maße und Lesezeit. |
| Seit deinem Zug | `recap_board.gd` über `bot_stage.summary_panel` | vor dem eigenen Wurf, A schließt. Daten klassisch `recap.gd`, Archipel `a_recap.gd` (zehn Güter als kleine Karten). |
| Tastenhinweise | `hud.set_hint_keys` (`key_hints.gd`) | unten rechts unter der Leiste. Esc ist überall Zurück (Tastenbild „Esc“), Tab die Pause; auf dem Brett öffnet Esc die Pause nur, wenn es nichts abzubrechen gibt. |
| Pause | `pause_menu.gd` | gleiches Menü, gleiche Töne. |
| Sieg | `victory_fx.gd`, `victory_stage.gd`, `victory_shot.gd`, `victory_board.gd` | Siegmoment (Mensch gewinnt: Abend, Feuerwerk, Standarte; Computer gewinnt: Laternenfest, Band), Blick mit freier Sicht auf Stadt oder Monument, dann Siegtafel im Abdeckbild; Spalten je Spiel (`columns`, `keys`). Video: `tools/siegmoment_video.tscn`. |
| Handel | `trade_panel.gd`, `offer_card.gd` | gleiches Fenster. |

**Gewollter Unterschied: die Aktionsleiste** (Mattis 20.12.2026: „Gehe beim klassischen Spiel zurück zu dem alten Design vor den Bildern. Dies soll eine der wenigen Unterschiede der UIs von Archipelago und klassisch sein.“). Bitte nicht wieder angleichen, auch nicht in Maßen oder Höhe:

- Klassisch (`scripts/ui/action_bar.gd`): Holzknöpfe mit gezeichnetem Symbol, 85 × 68 (Zug beenden 124, nur Symbol 56), Leiste 594–686 bei 720 Zeilen (`Hud.BAR_TOP`), keine Bilder.
- Volksfähigkeit (Mattis 20.12.2026: „Mache es in der UI sichtbarer, wenn die Fähigkeit up ist.“), `ability_mark.gd`, nur klassisch, das Archipel hat keine aufladbaren Fähigkeiten: Ring um das Wappen auf der Kachel und um das Porträt jeder Spielertafel. Bereit = geschlossener goldener Ring mit Schein und Stern; gesperrt = matter Ring mit Schloss (nur auf der eigenen Kachel); lädt = ein Ringstück je Zug, Wappen grau, restliche Züge als Zahl. Beim Bereitwerden leuchtet der Ring einmal auf, für Menschen mit leisem Ton. Goldring am Porträt heißt im klassischen Spiel nur „bereit“; wer am Zug ist, zeigen Rahmen und Einrückung.
- Archipel (`a_action_bar.gd`, Kacheln `a_picture_tile.gd`): Bildkacheln 90 × 96 (Zug beenden 98), Leiste 574–686: oben das Bild des echten Modells in der Volksfarbe (`tools/baubilder.gd` → `assets/baubilder/<volk>`), unten die Kosten als Symbole, Fehlendes auf Rot, gewählt mit Goldrand. Ertragsgebäude zeigt den Rohstoffhaufen, Werkstatt den Sägebock, Ausbauen den Doppelpfeil.

**Wofür ist ein Gut?** (Mattis 20.12.2026: „Es wird im Spiel nicht wirklich klar, wofür man seine Rohstoffe jetzt benutzen soll.“) Nur Archipel, Bilder statt Sätze. Alle Verwendungen stehen an einer Stelle, `scripts/archipel/a_purpose.gd`, abgeleitet aus `data/archipel.json`; Neues dort ergänzen, nirgends fest verdrahten.

- Zieltafel (`a_goal.gd`), fest unter dem Protokoll, 256 × 116: Bild der nächsten Monument-Stufe, je Ware Rohstoff → Ware mit „hab ich / brauche ich“, Zusatzbedingung als Bild. Golden, wenn bezahlbar und erfüllt. Sie gilt dem Menschen am Zug, in Zügen der Computer dem letzten Menschen.
- Stern = Monument, überall dasselbe Zeichen wie „0/3“ auf der Spielertafel: auf der Zieltafel, an der Werkbank und in der Waren-Spalte der eigenen Tafel (Stern = das Monument braucht noch mehr davon, matter Stern mit Haken = reicht). „Reicht“ trägt immer einen Haken, nie nur eine andere Farbe.
- Werkbank: unter jeder Ware kleine Bilder aller Verwendungen mit „hab ich / brauche ich“, auch auf gesperrten Karten hell.
- Leiste: Eine Kachel, die durch neue Güter bezahlbar wird, leuchtet einmal kurz auf (`FLASH_TIME`), kein Dauerblinken.
- Anleitung (F1): die fünf Ketten Rohstoff → Ware → wofür.

## Materialien

- **Holz:** warmes Mittelbraun, Maserung angedeutet, matt. Tisch, Rahmen, Häfen, Figuren-Grundkörper.
- **Pergament:** helles Creme, leicht fleckig. Zahlenchips, Karten, Leseflächen der Oberfläche.
- **Papier der Oberfläche:** dunkles, gealtertes Papier mit feinem Korn und wenigen Flecken, feine Goldlinien; kein Glanz, kein Glas, keine Unschärfe (`DESIGN.md`).
- **Bemalte Oberflächen:** Pastell, leicht entsättigt (Modelle Sättigung 0,72–0,8 im Shader, dunkle Töne leicht angehoben, matt; Bild 0,82 bei Kontrast 1,06 und Belichtung 0,97, dazu ein weicher dunkler Kartenrand in den Bildecken: seit dem Kartentisch, 23.12., ist die Spielwelt leicht gedämpft), keine Neonfarben, keine reinen Primärfarben.
- **Wasser:** einziges Material mit Glanz (Rauheit 0,32, Schaum 0,75), facettierte sanfte Wellen; empfängt keine Schatten (`assets/shaders/sea.gdshader`).
- **Licht:** tief stehende Sonne am Nachmittag, warm (`#ffd3a3`, 30° hoch, Stärke 2,15) mit langen, sehr weichen Schatten (nie schwarz, Deckkraft 0,9), kühles Fülllicht von der Gegenseite, helles Umgebungslicht vom pastelligen Himmel (0,45), Filmic-Tonemapping, sanftes Bloom (Softlight) und ein Hauch warmer Dunst. Umgebungsverdeckung zeichnet der Gelände-Shader (Kontaktschatten unter Requisiten, dunklere Fugen), weil der Mobile-Renderer kein SSAO hat. Figuren auf hellem Sockel mit deutlichem Bodenschatten. Figurenfarben werden im linearen Raum gegen das warme Licht ausgeglichen (`PIECE_LIGHT`, 1 / 0,86 / 0,7) und die Modelltextur vor dem Einfärben entsättigt, damit die Volksfarbe aus balance.json im Bild ankommt (Purpur nicht magenta). Glühen nur für Markierungen.
- **Rauch (Aufbau):** Kaminrauch ist eine geschlossene, weiche Fahne, die mit dem Wind zieht und das Licht der Welt annimmt (am Tag cremefarben, nachts gedämpft bläulich, nie leuchtend). Aller Rauch ist ein Zeichenaufruf (`scripts/dorf/d_rauch.gd`, Richtwerte in `WERTE`, Bewegung in `look_rauch.gdshader`). Kontrolle: `tools/dorf_rauch_shots.tscn`.
- **Schleier (Aufbau):** Was aus dem Nebelnetz ragt (Baumspitzen), trägt denselben Schleier wie das Land darunter, nie die volle Farbe. Beide rechnen mit `bi_schleier.gdshaderinc`; wer das Netz umbaut, passt `netz_hoehe` in `bi_wind.gdshader` mit an.
- **Regen (Aufbau):** Feine, lange Striche statt breiter Balken; am Boden gehen kleine, zarte Ringe auf (im Boden-Shader, kein eigener Zeichenaufruf). Bei reduzierter Bewegung keine Ringe. Werte: `TROPFEN` in `look.gd`, `ARTEN` in `we_niederschlag.gd`.
- **Feldkanten (Brett):** Der schmale Rand jeder Feldplatte über dem Sand trägt den Ton des Felds, nie einen dunklen Strich (`rim_h`, `rim_tone` in `terrain.gdshader`).
- **Bäume (Brett):** Unterseiten und Kanten sind schattiges Grün, keine dunklen Umrisslinien. Die Texturen der erzeugten Modelle hatten welche eingemalt; `tools/baum_umriss.py` nimmt sie heraus (für neue Baummodelle dort eintragen).
- **Bergtannen (Brett):** gezackte Zweigkränze wie die Waldtannen, dunkler und kühler, etwas Schnee auf der Spitze (`PINE_*` in `board_view.gd`).
- **Zufall in Shadern (Brett):** `hash()` aus `zufall.gdshaderinc` mit ganzen Zellkoordinaten, nicht `fract(sin(…) * 43758.5)`. Die Sinusformel gab unter Windows an Zellgrenzen verschiedene Werte: zerhackte Risse, gerade Nähte im Meer.
- **Platz unter Gebäuden (Brett):** heller gepflasterter Hof mit Randsteinen und sandfarbenen Fugen (`BASE_*` in `board_view.gd`), darunter ein weich auslaufender Schatten, kein harter Kreis.
- **Texturen der Requisiten (Brett):** `prop_*` werden beim Import auf 256 × 256 verkleinert (`process/size_limit`) und immer mit Mipmaps geladen; auch in 2560 × 1440 im nächsten Zoom ist kein Unterschied zu sehen. Häuser, Straßen und Sturm bleiben bei 512.
- **Sand und Acker (Brett):** feine Rippeln im Sand, gerade Furchen im Acker, Täler etwas dunkler und wärmer (`sand_*`, `acker_*`, `mulde_ton` in `terrain.gdshader`). Aus der Ferne laufen sie aus, statt zu flimmern.
- **Waldboden (Brett):** kleine, blasse Moospolster und einzelne gefallene Blätter in Ocker und Hellgrün (`moos_*`, `laub_*` in `terrain.gdshader`). Große Moosflecken sehen aus wie Tarnmuster.
- **Licht auf den Feldern (Brett):** Die Flächen der Feldplatten werden für das Licht halb zur Senkrechten gedreht (`hang_licht` in `terrain.gdshader`). Sonst liegen am rechten Feldrand harte dunkle Streifen, weil die Sonne nur 30° hoch steht. Die Form selbst bleibt.
- **Strand (Brett):** trockener Sand mit weichen Flecken, zum Wasser ein feuchter Saum mit gewelltem, weich auslaufendem Rand, dazu vereinzelt Muscheln und Kiesel (`strand.gdshader`). Ein Saum mit harter Kante sieht aus wie eine Tortenschicht.
- **Offene See:** ein leicht anderer Ton je Dreieck des Wellengitters (`felder` in `sea.gdshader`), damit große Wasserflächen nicht leer wirken. Weiche Farbwolken sehen dort aus wie Nebel. Küste und Sandgrund rechnet der Shader nur in Landnähe (`OFFEN_AB`).
- **Fenster am Abend (Aufbau):** Scheiben leuchten warm wie Kerzenlicht und gehen in der Dämmerung Haus für Haus an. Farbe `Kit.FENSTER` (ihr Alpha-Wert ist das Zeichen dafür), Ton und Stärke in `ABEND_SHADER` (`dekor.gd`), Beginn `FENSTER_AN` (`d_world.gd`).
- **Wasser (Aufbau):** Teiche, Seen und Meer teilen sich `look_wasser.gdshader`: am Ufer hell und durchsichtig, zur Mitte satter, jedes Dreieck schimmert für sich. Teiche haben keinen weißen Beckenrand, nur das Meer hat eine Brandung (`SURF` in `d_world.gd`). Dreiecksgröße: `WATER_STEP` und `SEA_RING`.
- **Rauch (Brett):** Öfen und Bauwagen ziehen eine weiche, helle Fahne aus überlappenden Ballen, ohne Umriss. Aller Rauch des Bretts ist ein Zeichenaufruf: `smoke.gdshader`, Zahl der Ballen `SMOKE_PUFFS` in `board_view.gd`.
- **Wolken (Archipel):** Unentdecktes liegt unter einer Decke aus runden, leicht facettierten Ballen: helle, warme Kuppen, kühle Fugen, klar gewellter Umriss und ein weicher Schatten auf dem Wasser. Beim Aufdecken zerfällt sie in einzelne Wölkchen. Form und Farben: `fog_bank.gdshader`, Deckung: `a_fog.gd`.
- **Lehmgrube (Aufbau):** Ausgestochene Grube statt Kegel: heller, trockener Kamm, darunter Stich, Absatz, Stich und dunkler, nasser Grund. Der Vorrat ist am Ziegelstapel abzulesen (sechs, drei, keiner); die leere Grube ist flach, hell ausgetrocknet und ohne Spaten. Die Grube liegt schräg im Hang (`_am_hang` in `d_world.gd`), damit kein Gelände durch den Boden stößt. Werte: `GRUBE*` in `bi_props.gd`.
- **Höfe (Aufbau):** Um jedes Gebäude ist das Gras weggetreten: festgetretene Erde im Ton der Trampelpfade, mit ausgefranstem Rand, vor der Tür etwas weiter. Sie liegt im Boden-Shader (Karte `hof` von `look.gd`, Werte in `HOF`), kein eigenes Mesh. Mauern und Tore stehen weiter im Gras.
- **Gezeichnete Zeichen der Oberfläche:** Jeder geglättete Kreis oder Bogen (`draw_circle`, `draw_arc`) ist ein eigener Zeichenaufruf. Zeichen aus vielen Formen sammeln sie in `scripts/ui/form_stapel.gd` und gehen als ein Aufruf hinaus, bildgleich (Beispiel `ability_mark.gd`). Was sich jedes Bild neu zeichnet, behält seinen Stapel.
- **Farbsehschwäche** (Test `test_terrain_colors_cvd`, Messung im Spielbild mit `tools/farbschwaeche_shots.tscn` und `tools/farbschwaeche.py`): Die Feldarten bleiben bei Rot-, Grün- und Blauschwäche (Machado 2009, voll ausgeprägt) paarweise mindestens ΔE 10 auseinander, getragen von der Helligkeit (23.12.: Stufen gespreizt, Farbton und Buntheit unverändert; vorher Wald–Lehm und Acker–Weide ΔE 7–8). Dazu trägt jede Feldart ihr Leitmerkmal als Form. Die rote Zahl auf 6/8 ist `#cc3e30`, heller als Warnrot, damit sie sich auch bei Rotschwäche über die Helligkeit von der dunklen Schrift abhebt; Ring und größere Ziffern kommen als Form dazu.
- **Messbarer Kontrast** (Test `test_palette_contrast`): Landschaften paarweise mindestens ΔE 20 (CIE-Lab) auseinander, Helligkeitsspanne mindestens 35 L* (Wald < Lehm < Gebirge < Weide < Acker < Wüste); Volksfarben mindestens ΔE 20 zu jeder Landschaft; Sandrand mindestens 15 L* heller als das Meer; Fugen und Rand im Brett-Sand, Wüste heller; Figurensockel mindestens 15 L* heller als der Sand.
- **Keine Konturen, kein Toon:** Figuren und Requisiten nutzen weiches Standardlicht mit Facetten und sanftem Gegenlicht am Rand (`toon.gdshader`, `prop_toon.gdshader`, Namen historisch). Chips haben einen Holzrand statt eines schwarzen Rings, Auswahlringe einen halbdurchsichtigen Schatten.

## Formen

- **Felder:** spitz oben (Ecken bei -30°, 30°, 90° …), Platte aus dem Code, Kantenlänge 1. Die Mitte bleibt frei für den Zahlenchip.
- **Requisiten:** ein Leitmerkmal je Landschaft, das aus TV-Entfernung allein reicht, plus Nebenrequisiten. Stehen im hinteren und seitlichen Innenbereich (r ≤ 0,75), nie auf der Randzone und nie auf dem Chip. Ursprung unten mittig, ≤ 1.500 Flächen, Texturen ≤ 512 px, ein Material je Modell. Gleiche Requisiten als `MultiMeshInstance3D`. Im selben Stil wie die Figuren. Requisiten bleiben luftig (`PROP_SCALE` 1,35), damit die Felder groß wirken und Bauplätze frei bleiben.
- **Objekte:** Sturmwolke 0,70 E breit, Hafen = Holzsteg im Code (kein Boot): Laufsteg 0,88 E vom Ufer ins Meer, Querkopf 0,56 E breit mit hohen Pollern, Fass, Seilrolle und Wimpel in Rohstofffarbe; Holztafel-Schild mit „2:1“ + Symbol auf Pergament-Kreis bzw. „3:1 ?“, immer gleich groß im Bild, Bauwagen (Osterei) 0,34 E lang. Maße und Regeln: Designkonzept Abschnitt 5 und 8.
- **Figuren (Vorschlag B, Mattis 17.12.):** Nur Dach, Fahne, Markisenstreifen und Straßenbelag tragen die Volksfarbe; Holz, Stein und Putz behalten ihre natürliche Farbe. Je Volk eigene Bauart: Handelsliga Fachwerk mit Marktstand, Straße aus Platten im Holzrahmen; Bergvolk Steinhaus mit Minentor und Burg mit Rundturm, Straße mit Steinrand; Waldläufer Blockhaus und Waldhaus mit Hochsitz, Bohlenweg; Seefahrerbund Fischerhaus auf dem Steg und Haus mit Leuchtturm, Steg mit Tau. Die Stadt ist immer klar größer als die Siedlung (mindestens 1,5-mal so hoch und breit) und trägt eine Fahne. Siedlung und Straße ≤ 1.500 Flächen, Stadt ≤ 3.000, ein Mesh, ein Material.
- **Schlüsselfarbe:** Im Modell ist alles, was die Volksfarbe tragen soll, reines Blau `#3F78FF`; `assets/shaders/toon.gdshader` färbt nur dieses Blau um. Sonst darf am Modell nichts Blaues sein.
- **Symbole und Icons:** auf dem Brett ohne Umriss (3D-Symbole über den Gebäuden). In der Oberfläche (2D) sind Symbole Linien in einer Strichstärke, Rohstoffe und Waren gestochene Münzen, Völker Wappenschilde (`scripts/ui/kt_art.gd`, `DESIGN.md`).

## Erzeugte Assets (Higgsfield)

Budget je Bereich: `docs/credit_plan.md`. Jede Generierung mit Bereich in `assets/credits_log.csv`.

- Vorgehen nach SPEC.md, Abschnitt „Assets mit Higgsfield“ und „Freigabe per Storyboard“. Die Freigabe ist ohne Ausnahme Pflicht. Einmalig und abgelaufen: In der Nacht 16./17.12. (bis 8:30) hatte Mattis ausdrücklich ohne Storyboard freigegeben; die Generierungen dieser Nacht stehen mit „Freikarte Nacht“ in `assets/credits_log.csv`.
- **3D (Standard ab 16.12.): Bild zu 3D.** Erst ein 2D-Konzeptbild (GPT Image 2.6, 1k, 1 Credit), nach Mattis’ OK daraus 3D mit Tripo H3.1 Image-to-3D, `face_limit` 1.500, PBR aus. Gilt für Figuren, neue Feld-Requisiten und Deko (siehe `docs/credit_plan.md`). Ein Einzelobjekt je Auftrag; mehrere Aufträge dürfen parallel laufen.
- Die ersten sechs Feld-Requisiten (deco_*) entstanden noch mit Tripo Text-to-3D. Ganze Feldplatten nie erzeugen lassen (Tripo macht daraus Ringe oder stellt sie hochkant), die Platte kommt aus dem Code.
- **Bewährter Bild-Prompt (Requisiten und Objekte):** wie der Figuren-Prompt, aber „Simple cartoon-style prop …, few details, …, no text, no logo, no base plate“ und danach „Prop: …“.
- **Bewährter Bild-Prompt (Figuren):** „Simple cartoon-style game piece for a cozy medieval board game, toon shading, bold dark outlines, bright flat colours, slightly exaggerated chunky proportions, very few details, single object, three-quarter view from above, plain light cream background, no text, no base plate“. Straßen ausdrücklich als „short straight flat road segment, long narrow rectangle lying flat“ beschreiben.
- **Figuren aus Rohform (Standard ab 17.12.):** Rohform im Code bauen (`tools/haeuser_bau.gd`), mit `tools/haeuser_referenz.tscn` schräg von vorn aufnehmen und GPT Image 2.6 als Vorlage geben: „Refine this blockout into a finished low-poly game piece … Keep the same camera angle, proportions, layout and colour zones. Faceted low-poly geometry, flat matte colours, no outlines, no cast shadow … in one pure saturated blue #3F78FF, nothing else is blue“. Danach Tripo H3.1; die Vorderseite liegt dann auf +X, also mit Drehung -90 normalisieren.
- **Bewährter Prompt-Anfang (Text-to-3D, alt):** „Small low-poly board game prop, … , matte hand-painted colors, single object, no background“. Negativ: „hexagon tile, plate, frame, text, letters, logo, photorealistic, raw wood color“.
- „Painted wooden toy“ vermeiden: Tripo liest das als rohes Holz und färbt alles orange-braun.
- Nach dem Herunterladen mit `tools/normalize_glb.gd` auf Größe und Ursprung bringen, dann unter `assets/models/` ablegen. Siedlung Breite 0,27, Stadt 0,45, Straße `0.62x0.2` (längs +X), Vorderseite nach +Z. Das Werkzeug verkleinert eingebettete Texturen dabei auf höchstens 512 × 512 (`MAX_TEX`); größere Texturen kosten nur Speicher, weil Figuren im Bild nur ca. 30–80 px groß sind.
- Jede Generierung in `assets/credits_log.csv` eintragen.
- **Effekte als Bildfolge (Sturm, 18.12.):** Startbild vor reinem Chroma-Grün (Nano Banana 3, 1k), daraus ein kurzes Video (Kling 4.0 Flash, Bild zu Video, 4 s, 720p, feste Kamera, Hintergrund bleibt grün), dann mit `tools/make_storm_flipbook.py` freistellen und als Raster ablegen (`assets/fx/sturm_wolke.png` + `.json` mit Blitzbildern). Abgespielt in 2D über dem Feld (`scripts/view/storm_cloud_fx.gd`). Ton: weiter der alte Sturm-Ton (Mattis, 18.12.).
