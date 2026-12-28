# Inselvölker – Spielbeschreibung und Entwicklungsplan

Dec 15, 2026 @Mattis

Spezifikation für die KI, die das Spiel umsetzt. Hier steht nur, was festgelegt ist. Alles andere entscheidest du selbst, etwa Architektur, Code-Struktur, UI-Details und Zusammensetzung des Kartenstapels.

## Rahmen

- Godot 4, GDScript.
- 3D im Brettspiel-Look: Spielbrett auf einem Tisch, Figuren wie aus Holz, Low-Poly. Bis die Regeln vollständig laufen, nur Platzhaltergrafik.
- 3–4 Spieler lokal an einem Bildschirm, jeder mit eigenem Controller; im Archipel 2–4.
- Darstellung: Kamera mit 62° Neigung. Die Insel liegt im Wasser. Die Aktionen des Zugs stehen in einer Aktionsleiste am unteren Bildrand.
- Gemeinsame Bausteine (Mattis 19.12.2026: „Vereinheitliche die beiden Spiele vom Design her.“): Klassisches Spiel und Archipel sehen aus wie ein Spiel. Spielertafeln, Protokoll, Meldungen, Würfel, Zugwechsel, Sturm, Ertragsschilder, „Seit deinem Zug“, Tastenhinweise, Pause und Siegtafel sind dieselben Bausteine am selben Ort mit demselben Verhalten; nur die Regeln unterscheiden sich. Gewollte Ausnahme (Mattis 20.12.2026): Die Aktionsleiste zeigt klassisch Holzknöpfe mit Symbolen, im Archipel Bildkacheln; nicht angleichen. Liste und Dateien: docs/stil.md, Abschnitt „Gemeinsame Bausteine“.
- Zuerst PC, später Port auf die Nintendo Switch. Deshalb: komplett per Controller bedienbar, ein einzelner quer gehaltener Joy-Con muss pro Spieler reichen, Text im Handheld-Modus (1280 × 720) lesbar.
- Computergegner mit Schwierigkeitsstufen (Leicht, Mittel, Schwer) sind Teil von Version 1 (Mattis 17.12.2026).
- Online (Mattis 18.12.2026, hebt die alte Regel „Online nur über Steam Remote Play Together, kein eigener Netzcode“ auf: „Baue es trotzdem ein und mache es besser und sicherer als die Steam-Verbindung.“): eigenes Online-Spiel für den klassischen Modus. Der Host führt die Partie und prüft jede Aktion; Gäste schicken nur Wünsche und sehen nur, was sie sehen dürfen (keine fremden Entwicklungskarten, kein Zufall im Voraus). Verschlüsselte Verbindung mit Einladungscode, kein eigener oder kostenpflichtiger Server. Mattis 19.12.2026: „Baue es so, dass Spieler nichts einstellen müssen und so, dass es einfach ist.“ – ein kurzer Code, keine Router-Einstellung; Host und Gast finden sich über kostenlose öffentliche Dienste, die weder Adressen noch Spielinhalte lesen können, und verbinden sich direkt. Mattis 20.12.2026: Das Archipel geht ebenfalls online, im selben Umfang; der Gastgeber wählt Modus und Brettgröße vorab unter „Online hosten“ (#284), in der Lobby wechselt er nur noch den Modus. Aktionen und Zustand des Archipels gehen allgemein über die Leitung (keine Regel einzeln verdrahtet), der Nebel bleibt geheim. Mattis 22.12.2026: „Mache den Online-Code viel kürzer.“ – Der Einladungscode hat 6 Zeichen (z. B. `K7P-2QX`), gesichert über einen Schlüsselaustausch mit dem Code als Passwort; der Gastgeber nimmt jeden neuen Gast an oder lehnt ab, während der Partie kommt niemand Neues hinein. Aufbau, Sicherheit und Stand: docs/online.md.
- Mittel spielt Wächter aus und kauft Entwicklungskarten, sobald ihm höchstens 2 Wächter zur Stärksten Wache fehlen. Schwer nutzt je Volk eigene Planwerte (`scripts/ai/planner.gd`, PEOPLE, je Brett zusätzlich PEOPLE_BOARD), damit bei vier Schweren jedes Volk 22–28 % gewinnt.

## Spielregeln

Ziel: als Erster im eigenen Zug 10 Siegpunkte erreichen, auf dem großen Brett 15, auf dem sehr großen 20 (Mattis 22.12.2026: „je größer das Feld, desto mehr Punkte“; `win_points` je Brett-Preset in `data/balance.json`). Auf dem großen Brett hat jeder 7 Siedlungen, 6 Städte und 20 Straßen, auf dem sehr großen 9, 8 und 25 statt 5, 4 und 15, sonst wären 15 bzw. 20 nicht sicher erreichbar (23.12.2026). Das Ziel ist nur die Vorgabe: Spieler 1 (online der Host) stellt es in der Lobby ab 5 ein (LT/RT bzw. H/N, Mauspfeile neben „Ziel: N Punkte“; Mattis 22.12.2026), höchstens bis zum sicher Erreichbaren des Bretts (alle Siedlungen und Städte plus beide Titel, ohne Siegpunktkarten: Normal 17, Groß 23, Sehr groß 25); am Rand ist der Pfeil ausgegraut. Kann niemand mehr Punkte holen (Stapel leer, keine Siedlung oder Stadt mehr baubar, kein Titel mehr zu gewinnen), endet die Partie: Es gewinnt, wer die meisten Punkte hat, bei Gleichstand wer sie zuletzt erreicht hat. Ein Wechsel der Brettgröße setzt es auf deren Vorgabe zurück; Spielstand und Online-Gäste übernehmen den eingestellten Wert. Gewonnen wird nur im eigenen Zug: Wer das Ziel außerhalb seines Zugs erreicht, gewinnt zu Beginn seines nächsten Zugs. Im Archipel gibt es kein Punkteziel.

**Spielfeld:** zufällig erzeugte Insel aus Sechseckfeldern, umgeben von Meer. Jedes Landfeld außer der Wüste trägt eine Zahl von 2 bis 12 außer 7. Häfen an der Küste tauschen 3:1 (beliebiger Rohstoff) oder 2:1 (ein bestimmter Rohstoff).

**Brettgröße:** Standard sind 19 Landfelder: 1 Wüste, je 4 Wald, Weideland und Ackerland, je 3 Hügel und Gebirge. Dazu 9 Häfen: 4 allgemeine (3:1) und 5 Rohstoffhäfen (2:1, je Rohstoff einer). Größere Bretter werden unter „Neues Spiel“ (online unter „Online hosten“) gewählt, die Lobby zeigt die Größe nur an (Mattis: „Mapgröße auch bei der Voreinstellung auswählbar machen, nicht in der Lobby“). Sie behalten dieselben Verhältnisse, auch für Wüsten und Häfen. Die Bank hat je Rohstoff 19 Karten, auf dem großen Brett 24, auf dem sehr großen 29 (Mattis 23.12.2026; `bank_per_resource` je Brett-Preset). Die Werte stehen in `data/balance.json`. Jedes Startbrett ist fair: 6 und 8 nie nebeneinander, gleiche Zahlen nie nebeneinander, höchstens 2 gleiche Landschaften zusammenhängend, jeder Rohstoff mit genug Ertrag.

**Osterei:** In genau einem Waldfeld je Partie steht ein Bauwagen.

**Landschaften:** Wald → Holz · Hügel → Lehm · Weideland → Wolle · Ackerland → Getreide · Gebirge → Erz · Wüste → nichts, Startfeld des Sturms.

**Aufbau:** Jeder wählt ein Volk, jedes Volk nur einmal. Reihum setzt jeder 1 Siedlung und 1 angrenzende Straße, danach in umgekehrter Reihenfolge noch einmal. Die zweite Siedlung bringt sofort je 1 Rohstoff der angrenzenden Felder.

**Zug:**

1. Mit 2 Würfeln würfeln. Zielzustand (in Arbeit): Zu Zugbeginn wackeln die großen Würfel, der aktive Spieler würfelt mit A oder durch Schütteln des Controllers, danach landen die Würfel auf dem Brett. Felder mit dieser Zahl produzieren: 1 Karte pro angrenzender Siedlung, 2 pro Stadt.
2. Handeln und bauen in beliebiger Reihenfolge. Gehandelt wird nur mit dem aktiven Spieler, mit der Bank 4:1 oder über Häfen.
3. Höchstens 1 Entwicklungskarte ausspielen.
4. Volksfähigkeit einsetzen, falls aufgeladen.
5. Zug beenden.

**Baukosten:**

| Bau | Kosten |
| --- | --- |
| Straße | 1 Holz, 1 Lehm |
| Siedlung | 1 Holz, 1 Lehm, 1 Wolle, 1 Getreide |
| Stadt (ersetzt eine Siedlung) | 3 Erz, 2 Getreide |
| Entwicklungskarte | 1 Wolle, 1 Getreide, 1 Erz |

Neue Siedlungen liegen am eigenen Straßennetz und halten mindestens zwei Kanten Abstand zu jedem anderen Gebäude.

**Die 7:** Niemand produziert. Wer mehr als 7 Rohstoffkarten hat, wirft die Hälfte ab (abgerundet). Der aktive Spieler versetzt den Sturm auf ein anderes Feld, das dann nicht produziert. Danach zieht er einem Spieler mit Gebäude an diesem Feld 1 zufällige Karte.

**Entwicklungskarten:** Wächter (Sturm versetzen und 1 Karte ziehen) · Wegebau (2 Straßen gratis) · Fund (2 beliebige Rohstoffe aus der Bank) · Handelsmonopol (einen Rohstoff nennen, alle geben dir ihre Karten dieser Art) · Siegpunkt (1 verdeckter Punkt).

**Gleichzeitige Regeln:** Wo mehrere Regeln, Völker oder Karten im selben Moment greifen (Abwerfen, leere Bank, Gleichstand bei Handelsweg oder Wache, Sieg außerhalb des eigenen Zugs), gilt die feste Reihenfolge in docs/reihenfolge.md: wer am Zug ist zuerst, dann in Zugreihenfolge; Regel des Spiels vor Fähigkeit des Volks.

**Siegpunkte:** Siedlung 1 · Stadt 2 · Siegpunktkarte 1 · Längster Handelsweg 2 (mind. 5 zusammenhängende Straßen, länger als alle anderen) · Stärkste Wache 2 (mind. 3 ausgespielte Wächter, mehr als alle anderen).

## Völker

Jeder Spieler führt ein Volk. Alle Zahlen sind Startwerte und müssen ohne Codeänderung anpassbar sein. Maßgeblich ist `data/balance.json`; die Tabelle zeigt den aktuellen Stand (Variante B).

| Volk | Spielweise | Passiv | Aktiv (Abklingzeit) | Schwäche |
| --- | --- | --- | --- | --- |
| Handelsliga | Tauschen statt selbst produzieren | Bankhandel 3:1 statt 4:1 | Markttag (5 Züge): 1 Rohstoff 1:1 mit der Bank tauschen | Muss bei einer 7 schon ab 7 Karten abwerfen statt ab 8 |
| Bergvolk | Früh auf Städte gehen | Städte kosten 2 Erz statt 3 | Tiefer Stollen (4 Züge): 1 Erz aus der Bank, wenn ein eigenes Gebäude an einem Gebirge liegt | Bankhandel 6:1 statt 4:1 |
| Waldläufer | Breit ausdehnen, Sturm aushalten | Ein Feld mit Sturm liefert ihnen trotzdem 1 Karte pro Gebäude | Pfadfinder (5 Züge): 1 Straße kostenlos bauen | Städte kosten 5 Erz statt 3 |
| Seefahrerbund | Küste und Häfen nutzen, Führende bremsen | Ein Hafen gilt schon, wenn eine eigene Straße an ihn grenzt. Großer Laderaum: wirft bei einer 7 erst ab 11 Karten ab | Kaperfahrt (4 Züge): einem Spieler mit mehr Siegpunkten 1 zufällige Rohstoffkarte ziehen | Siedlungen abseits der Küste kosten 1 Holz extra (nur zu viert auf dem normalen Brett) |

- **Anpassung je Brett und Spielerzahl** (`tuning` je Volk in `data/balance.json`, Ziel 22–28 % Siegquote je Volk in der Simulation): Seefahrerbund zahlt den Holzaufschlag nur zu viert auf dem normalen Brett. Zu viert (Messung 23.12.2026 je Stufe mit `tests/ki_sim.gd`, Siegziel je Brett): normales Brett Tiefer Stollen 5 und Pfadfinder 4 Züge (Pfadfinder seit 28.12.2026); großes Brett Pfadfinder 4, Tiefer Stollen 5, Kaperfahrt 5 Züge, Bergvolk-Bankhandel 5:1 (Stand #307); sehr großes Brett Markttag 7, Tiefer Stollen 3, Pfadfinder 4 Züge, Bergvolk-Bankhandel 5:1. Großes Brett bei jeder Spielerzahl: Markttag 6 Züge. Zu dritt (Ziel 28–38 % je Volk, Messung 23.12.2026 je Stufe): Pfadfinder 6 Züge (sehr großes Brett 5), auf dem sehr großen Brett Markttag 7 und Tiefer Stollen 3 Züge; Schwer zusätzlich mit eigenen Planwerten zu dritt (`PEOPLE_PLAYERS` in `scripts/ai/planner.gd`). Die Völker-Tafel in der Lobby zeigt die Werte für Brett und Spielerzahl.
- Aktive Fähigkeiten nur im eigenen Zug nach dem Würfeln, höchstens einmal pro Zug. Die Abklingzeit zählt eigene Züge und startet leer.
- **Stufen der Fähigkeit** (nur klassisches Spiel, Mattis 22.12.2026): Jede Fähigkeit startet auf Stufe 1 und lässt sich zweimal verbessern, gekauft wie ein Bau über die Fähigkeits-Kachel (Auswahl „nutzen“ / „Stufe kaufen“, mit Zurück rücknehmbar). Stufe 2: doppelte Menge (2 Karten, 2 Erz, 2 Straßen). Stufe 3: dazu 1 Zug kürzere Abklingzeit (mindestens 2). Preise je Volk in `level_costs` (Stufe 2 etwa Siedlungs-, Stufe 3 etwa Stadt-Niveau), Stärke je Stufe in `ability_levels` in `data/balance.json`. Die Stufe zeigen drei Perlen oben auf dem Fähigkeit-Ring (erreichte golden). Computer kaufen, wenn es ihr nächstes Ziel nicht verzögert.
- Jedes Volk hat eine Farbe und ein Symbol, damit es auch ohne Farbsehen erkennbar ist.
- Balancing-Ziel: Jedes Volk gewinnt 22–28 % der 4er-Partien. Dafür eine Headless-Simulation mit Bots bauen. Dieselben Bots sind auch die spielbaren Computergegner.

## Archipel

Zweiter Modus für 2–4 Spieler, lokal und online, im Spiel „Archipel“ (EN „Archipelago“; seit 23.12.2026 ohne „Test“) (Konzept: docs/inselvoelker_2_0.md, Stand und Regeln seit #270: docs/archipel_testmodus.md). Jeder startet auf seiner Heimatinsel mit Heimatfeld (Werkstätten und Monument), jedes Zahlenfeld hat einen Besitzer und Stufen 1–3. Ein Seeweg wird wie eine Straße gebaut und verbindet dauerhaft eine Insel; ihre Erträge liegen sofort im Lager, das Schiff darauf ist reine Ansicht. Seekarte, Ladung, Proviant, Segel und Abreißen gibt es nicht mehr. Gewonnen hat, wer im eigenen Zug sein Monument fertig baut.

## Aufbau (Vorschau)

Dritter Modus mit dem Arbeitsnamen „Aufbau“ (Mattis 24.12.2026; den Namen wählt er später). Kehrtwende am 24.12.2026 (Mattis: „Nicht die originale Map, sondern ein komplett neues Spiel. Man ist am Boden, sieht kein Wasser und muss mit den Siedler-Rohstoffen ein Dorf bauen.“): ein eigenständiges Aufbauspiel in Bodenperspektive – eine Lichtung im Wald ohne Wasser und ohne Sechseckbrett, Insulaner ernten Holz, Lehm, Getreide, Wolle und Erz, tragen sie ins Lager und bauen ein frei gesetztes Dorf. Kein Nachbau anderer Spiele; Grafik nur aus dem Code, ohne Higgsfield. Seit dem 25.12.2026 ohne `--dev` wählbar: „Neues Spiel“ zeigt drei Modus-Karten, die dritte ist „Aufbau (Vorschau)“. Konzept, Bedienung, Stufen und offene Entscheidungen: docs/aufbau_neu.md; Werte in `data/dorf.json`; Code in `scripts/dorf/`. Der frühere Aufbau auf dem Brett (docs/aufbau.md, `scripts/aufbau/`, Werte in `data/aufbau.json`) ist abgelöst: Er bleibt nur noch über „Online hosten“ mit `--dev` erreichbar, bis Online, Speichern, Computer und Handel ins Dorf übernommen sind, und wird dann gelöscht. Klassisch und Archipel bleiben davon unberührt.

## Handkarten und Controller

- **Hauptmenü (Mattis 18.12.2026):** Fortsetzen (ganz oben, nur mit Spielständen; lädt die jüngste Partie direkt, Mattis 24.12.2026) · Neues Spiel · Spiel laden (nur mit Spielständen) · Anleitung (beginnt immer von vorne) · Optionen und Spiel beenden nebeneinander in einer Zeile (Links/Rechts wechselt), Beenden mit Sicherheitsfrage. Mitwirkende sowie Erfolge & Statistik stehen in den Optionen. Die Optionen sind in Bereiche geteilt (Ton, Spiel, Steuerung, Grafik, Anzeige, Mehr; 25.12.2026): links die Bereiche und „Zurück“, rechts nur die Zeilen des gewählten Bereichs; Hoch/Runter läuft durch alle Zeilen, LB/RB oder ein Klick wechselt den Bereich. Passt die Spalte nicht in die Höhe (Handy quer, große Schrift), stehen die Bereiche als Leiste oben. Einzige Unterseite ist die Tastenbelegung. Das Pausemenü zeigt seine Einträge in vier Gruppen mit feiner Linie dazwischen (Weiter | Regeln kurz, Verlauf, Optionen | Speichern, Aufgeben, Neu starten | Zurück zum Hauptmenü, Spiel beenden; 25.12.2026); Reihenfolge und Einträge sind unverändert. Sieg-Erfolge (Inselherrschaft, Sieg mit einem Volk, alle Völker, Blitzsieg, Weite See) zählen nur, wenn das Siegziel mindestens die Vorgabe des Bretts ist (10/15/20; Mattis 23.12.2026); das Archipel spielt immer auf seine Vorgabe. Testpartie nur mit Startargument `--dev`.
- **Wie zuletzt (24.12.2026):** „Neues Spiel“ (Modus, Controller, Spieler, Brett, Siegpunkte) und die Lobby (Volk je Mensch, Zahl und Stufe der Computer) sind auch nach einem Neustart so vorbelegt wie beim letzten Spielstart; alles bleibt änderbar.
- **Neues Spiel:** Zuerst die Modus-Auswahl als drei Karten mit gezeichnetem Motiv (Klassisch, Archipel, Aufbau (Vorschau); die zuletzt gespielte ist vorgewählt; Links/Rechts wählt, A nimmt, B zurück; `scripts/ui/mode_cards.gd`, 25.12.2026). Danach für Klassisch und Archipel eine Tafel mit Modus (Klassisch oder Archipel), Anzahl Controller (Geräte, die Tastatur zählt als eins), Anzahl Spieler (Menschen) und Brettgröße, Spieler ≥ Controller; mehrere Spieler können sich einen Controller teilen. Danach die Lobby; das Gerät, das „Weiter“ drückte, ist dort schon beigetreten. Computergegner füllen auf.
- **Beitritt:** In der Lobby weist eine beliebige Taste (außer Zurück) dem Gerät einen Spielerplatz zu, auch jede Taste der Tastatur. Die Art des Controllers (Joy-Con, Pro Controller, Xbox, PlayStation, Tastatur) wird automatisch erkannt, die Tastenbilder passen sich an. Danach wählt jeder sein Volk mit dem eigenen Gerät und meldet sich bereit. In der Lobby werden auch Siegziel und Spielgeschwindigkeit gewählt. Die Spielgeschwindigkeit (Mattis 19.12.2026) ist eine einzige Einstellung, auch in den Optionen und im Pausemenü änderbar: Sie wirkt sofort auf alles, worauf man wartet (`scripts/core/tempo.gd`), nie auf Musik, Umgebung, Menüs und Eingaben; Lesezeiten kürzt sie nicht. Die Würfel fliegen immer gleich schnell wie bei „Normal“, bei Menschen, Computern und online (Mattis 23.12.2026); das Tempo kürzt nur die Pausen davor und danach. Online bestimmt der Host den Takt der Computer, die Einblendungen richtet jeder für sich ein. Computer nehmen nie ein Volk, das ein Mensch gewählt hat oder ansieht. Mit Y (Tastatur I/F1) zeigt jeder auf seiner Karte die Fähigkeiten aller Völker an (Spielweise, Passiv, Aktiv mit Abklingzeit, Schwäche, Werte aus `data/balance.json`).
- **Tastatur:** überall gleich: Enter/Leertaste = A, Pfeile/WASD = Steuerkreuz, Tab = Start. Esc ist überall „Zurück“ (wie B; auch Rechtsklick): bricht die laufende Auswahl ab bzw. schließt das oberste Fenster (auch den Handel, Schritt für Schritt; ein offenes eigenes Angebot wird zurückgezogen). Gibt es im Spiel oder in der Anleitung nichts abzubrechen, öffnet Esc die Pause; Esc in der Pause schließt sie. Tab bleibt Pause. Die Rücktaste löscht nur in Namens- und Code-Eingabe.
- **Sichtbarkeit (Mattis-Entscheidung 16.12.):** Rohstoffkarten aller Spieler liegen offen: rechts neben jeder Spielertafel eine Reihe der 5 Rohstoffe mit Anzahl (0 ausgegraut), die bei jeder Änderung kurz aufleuchtet. Entwicklungskarten sieht nur ihr Besitzer, für alle anderen nur die Anzahl. Option „Rohstoffe offen“ (Standard an); aus = klassisch verdeckt, nur die Kartenzahl.
- **Zugwechsel:** Zwischenbildschirm „\[Volk\] ist am Zug – A drücken“, den nur der Controller dieses Spielers bestätigen kann. Er ist nur noch wegen der Entwicklungskarten nötig: diese werden sofort ausgeblendet und erst danach eingeblendet; die Rohstoffe bleiben offen.
- **Option:** Entwicklungskarten nur sichtbar, solange eine Taste gehalten wird.
- **Handelsangebot:** Der Empfänger sieht nur das Angebot und ob er es bezahlen kann. Er nimmt mit seinem eigenen Controller an oder lehnt ab.
- **Abwerfen bei 7:** Betroffene Spieler nacheinander, jeweils mit Zwischenbildschirm.
- **Diebstahl:** Bei offenen Rohstoffen sehen alle, welche Karte gezogen wurde; sonst erscheint nur „1 Karte gestohlen“.
- **Controller getrennt** (klassisch und Archipel): Das Spiel pausiert mit „Controller von X getrennt“, bis ein beliebiges Gerät den Platz mit A übernimmt (kurze Schutzzeit gegen versehentliches Übernehmen); Computer und Zeitschritte ruhen. Sind mehrere getrennt, fragt „Wer bist du?“ nach dem eigenen Platz. Gehaltene Würfel werden dabei abgelegt, nicht geworfen. Fokusverlust, Minimieren oder Standby pausieren lokal ebenso (online nie).
- **Spieler verlässt** (Pausemenü, „Aufgeben“): Am eigenen Tisch wählt man Pausieren, Computer übernimmt oder ohne ihn weiter (seine Figuren bleiben, seine Karten gehen zurück, er ist nie mehr am Zug). Online übernimmt ein Computer; nach einem Verbindungsabbruch holt die Rückkehr den Platz zurück.

## Assets mit Higgsfield

Du darfst Assets über die Higgsfield-CLI erzeugen, mit höchstens **1.000 Credits pro Monat** (Higgsfield PLUS). Kosten pro Versuch laut Higgsfield-Kostenabfrage, Stand Dezember 2026:

| Asset | Menge | Modell und Kosten pro Versuch |
| --- | --- | --- |
| Landfelder inkl. Meer und Küste | 8 | Tripo Text-to-3D, 5 Credits |
| Spielfiguren: Straße, Siedlung, Stadt je Volk | 12 | Tripo, 5 Credits. Meshy 6 (25 Credits) nur, wenn Tripo nicht reicht |
| Sturm, Würfel, Hafen, Zahlenchip | 4 | Tripo, 5 Credits |
| Kartenmotive, Volkswappen, Porträts | 18 | Standard-Bildmodell in 1k, 1–2 Credits |
| Hintergrundmusik, instrumental, loopbar | 3 Stücke à ca. 2 Min. | ElevenLabs Music v2.5, ca. 17 Credits |

- **Stil:** Low-Poly, Figuren wie bemaltes Holz, eine gemeinsame Farbpalette, jedes Volk in seiner Farbe. 3D als GLB mit höchstens 5.000 Flächen.
- **Kosten:** Vor jeder Generierung die Kosten abfragen. Jede Generierung mit Asset, Modell und Credits in `assets/credits_log.csv` eintragen.
- **Grenzen:** Höchstens 4 Versuche pro Asset, danach mich fragen. Bei 800 Credits (80 %) mir Bescheid geben, aber nicht anhalten. Aufteilung je Bereich: docs/credit_plan.md; liegt ein Bereich über Plan, mir melden.
- **Nur ein Agent** erzeugt Assets, auch wenn mehrere parallel arbeiten.
- **Ohne meine Zustimmung nicht:** Videos, Upscaling, teurere Modelle als oben.
- **Soundeffekte** aus einer freien CC0-Bibliothek oder (Mattis 17.12.2026) mit Higgsfield Mirelo SFX, wie jede Generierung nur nach Storyboard und OK.

### Freigabe per Storyboard (Pflicht für jeden Agenten, ohne Ausnahme)

Vor jeder Aktion, die Higgsfield-Credits verbraucht (Bild, Video, 3D, Musik, Upscaling, jeder Neuversuch):

1. **Storyboard ohne Credits erstellen:** eine grobe Fassung dessen, was entstehen soll, z. B. Skizze, Blockout in Godot oder Blender, Layout als SVG oder Mockup mit Platzhaltern. Bei Musik: Stimmung, Tempo, Instrumente und Länge als Text.
2. **Screenshot über die Telegram-Verbindung an mich schicken**, dazu: Asset, Zweck, geplanter Prompt, Modell, Einstellungen, Kosten laut Kostenabfrage, Versuch Nr. x von 4, aktueller Budgetstand.
3. **Auf meine Freigabe warten.** Generiert wird nur nach einem ausdrücklichen „OK“ von mir in Telegram. Ohne Antwort wird nicht generiert, dann an etwas anderem weiterarbeiten.
4. Eine Freigabe gilt nur für genau die gezeigte Generierung. Ändern sich Prompt, Modell, Einstellungen oder Kosten, braucht es ein neues Storyboard.
5. Bei Änderungswünschen das Storyboard anpassen und erneut schicken.

Mehrere Assets dürfen in einem Storyboard gebündelt werden, jedes Asset braucht aber eine eigene Freigabe.

## Reihenfolge

1. Alle Regeln und den lokalen Multiplayer mit Platzhaltergrafik umsetzen, bis eine komplette Partie spielbar ist.
2. Die Völker einbauen.
3. Grafik und Sound: Assets nach dem Abschnitt „Assets mit Higgsfield“ erzeugen. Platzhalter so anlegen, dass sie sich einfach austauschen lassen.
4. Balancing, Menüs und ein kurzes Tutorial.
