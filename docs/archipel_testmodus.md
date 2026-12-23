# Archipel (Testmodus) – Stand und Vereinfachungen

18.12.2026 · Umsetzung von [inselvoelker_2_0.md](inselvoelker_2_0.md) (Fassung 3) als zusätzlicher Modus. Das heutige Spiel bleibt unverändert. Ziel: testen, ob es Spaß macht.

## Stand 22.12.2026: neues Spielkonzept und Seeweg als Straße (#270)

Seit #270 gelten diese Regeln; wo die älteren Abschnitte weiter unten (Seekarte, Proviant, Segel, Hafenlager,
Ladung, Abreißen, Schiffe in Runden) etwas anderes sagen, sind sie überholt und bleiben nur als Verlauf stehen.

- Heimatfeld in der Mitte der Heimatinsel: dort stehen die Werkstätten (eine je Ware) und das Monument.
- Jedes Zahlenfeld hat einen Besitzer (auch in der Mitte). Ein Dorf erschließt die freien Felder ringsum auf
  Stufe 1; Ausbau bis Stufe 3, Ertrag 1/2/4 plus 1.
- Start: fünf eigene Felder auf Stufe 1 und die Werkstatt des stärksten Rohstoffs. Jeder hat eine eigene kleine
  Insel mit dem fehlenden Rohstoff.
- Mitte: 12/15/18 Zahlenfelder zu zweit/dritt/viert, alle Zahlen kommen vor.
- Herstellen so oft, wie das Lager reicht. Abreißen gibt es nicht mehr.
- Ein Seeweg wird wie eine Straße gebaut (Kachel in der Bauleiste, Ziel auf der Karte). Erträge verbundener
  Inseln liegen sofort im Lager. Schiffsverwaltung, Seekarte, Hafenlager, Ladung, Proviant und Segel sind
  entfernt. Jeder Seeweg hat ein Schiff, das ruhig auf ihm pendelt (reine Ansicht); die Spielertafel zählt
  darum nur die Seewege.
- Monumentkosten nutzen bei jedem Volk alle fünf Waren; Waldläufer: Wald bringt 1 Holz mehr.
- Gewonnen hat, wer sein Monument fertig baut, und nur im eigenen Zug. Reihenfolge bei gleichzeitigen Erträgen
  und faire Startbretter: [reihenfolge.md](reihenfolge.md).
- Alte Archipel-Spielstände werden freundlich abgelehnt (neue Partie).
- 2–4 Plätze, auch online (Gastgeber wählt den Modus unter „Online hosten“ und in der Lobby, [online.md](online.md)).

## Wo was liegt

| Teil | Datei |
| --- | --- |
| Werte | `data/archipel.json` |
| Karte | `scripts/archipel/a_board.gd` |
| Regeln | `scripts/archipel/a_game.gd` |
| Computergegner | `scripts/archipel/a_bot.gd` |
| Regeltests | `tests/archipel_tests.gd` |
| Simulation | `tests/archipel_sim.gd` (mit `--alle` spielt jede Partie weiter, bis alle fertig sind) |
| Verlauf einer Partie | `tests/archipel_trace.gd` |
| Spielbildschirm (Ablauf, Eingabe) | `scripts/archipel/a_screen.gd` |
| Bauliste und Platzwahl | `scripts/archipel/a_build.gd` |
| HUD (Spielertafeln, Knopfleiste, Listen, Anleitung) | `scripts/archipel/a_hud.gd` |
| Karte für die heutige Brett-Ansicht | `scripts/archipel/a_view_model.gd` |
| Gebäude, Häfen, Schiffe, Nebel | `scripts/archipel/a_extras.gd` (auch die Lage der sieben Bauplätze je Feld, `SLOTS`), Gebäude in `a_bauten.gd` mit Bewegungen in `a_bauten_leben.gd`, übrige Formen in `a_models.gd`; Kacheln der Leiste: `tools/baubilder.tscn` |
| Seewege und Schiffe (reine Ansicht) | Bahnen in `scripts/archipel/a_shipping.gd`, Wegsuche in `a_sealanes.gd` und `a_track.gd`, Schiffe in `a_fleet.gd` |
| Spielstand | `scripts/archipel/a_save.gd` (Ordner `saves/archipel`) |
| Test des Bildschirms | `tests/archipel_screen_test.tscn` |
| Bilder | `tools/archipel_shots.tscn` (braucht ein Fenster) |
| Bilder der Werkbank | `tools/werkbank_shots.tscn` (braucht ein Fenster; `--text=130`, `--lang=en`) |

## So startet man

Hauptmenü → „Neues Spiel“ → Zeile „Modus“ auf „Archipel“ (bis 23.12.2026 „Archipel (Test)“) → Weiter → Lobby wie gewohnt. Voreingestellt bleibt „Klassisch“. Liegt eine gespeicherte Archipel-Partie vor, bietet die Zeile „Modus“ zusätzlich „Archipel fortsetzen“.

Aufruf: `godot --headless --audio-driver Dummy --path . -s res://tests/archipel_sim.gd -- 200 1 4`

## Mattis' Entscheidungen vom 18.12.

- Partie 50–70 Minuten ist in Ordnung.
- Dörfer und Handelsposten sind überall erlaubt, auch auf fremden Heimatinseln.
- Das Monument steht auf der eigenen Heimatinsel: auf einer festen Landzunge an der Nordküste, dahinter liegt nur Meer. Die Baustelle (Fundament, Gerüst, Baustoff, Fahne) ist ab Spielbeginn zu sehen und wächst mit jeder Stufe (`scripts/archipel/a_monument_site.gd`). Im eigenen Zug springt ein Klick auf die eigene Baustelle zur Monument-Kachel der Leiste; ist die Kachel gewählt, leuchtet die Baustelle (Mattis 19.12.2026).
- Die Karte ist vernebelt; Häfen decken sie auf.
- Auf der Hauptinsel liegt ein zufälliger Handelshafen (siehe unten).

## Vereinfachungen gegenüber dem Konzept

Stand bis 21.12.2026; durch #270 teils überholt (siehe oben).

- **Startaufstellung von selbst:** 2 Dörfer und 2 Wege stehen schon, eines davon an der Küste. Es gibt keine Setzrunde.
- **Mehr Startgebäude:** an jedem Startdorf 3 Gratis-Gebäude statt 1. Mit 1 Gebäude brachte eine ganze Runde oft nichts.
- **Fehlender Rohstoff getauscht:** Der Handelsliga fehlt Stein, dem Seefahrerbund Lehm (im Konzept umgekehrt). Ohne Lehm lässt sich nichts bauen; die Seefahrer können ihn mit Starthafen und Schiff sofort holen, die Handelsliga konnte das nicht. Jeder startet mit 2 Stück seines fehlenden Rohstoffs.
- **Herstellen von Hand (Mattis 19.12.2026):** Werkstätten arbeiten nicht mehr von selbst. Im eigenen Zug stellt der Spieler an der Werkbank Waren her: 2 Rohstoffe werden 1 Ware, ohne Bauaktion, sofort nutzbar (Monument, Ausbau, Schiff). Je Werkstatt und Zug so viele Herstellungen wie ihre Stufe (`workshop_capacity`); nicht genutzte Kraft verfällt.
- **Jede Werkstatt kann nur eine Sache (Mattis 19.12.2026):** Sie stellt die Ware ihres Felds her; wer eine andere Ware will, muss ein passendes Feld mit einem eigenen Dorf erschließen. Beim Bau gibt es keine Waren-Wahl. Werkstätten aus alten Spielständen behalten ihre Ware. Die Regel steht an einer Stelle: `AGame.workshop_makes`.
- **Schiffe fahren in Runden (Mattis 20.12.2026):** Am Ende des eigenen Zugs fährt jedes Schiff mit Seeweg los, zu Beginn des nächsten eigenen Zugs legt es an und bringt seine Ladung. Über See kommt nur in diesem Moment etwas. Ereignisse: `ship_departed` {player, island, ships, sails, provision} und `ship_arrived` {player, island, ships, goods, sail, provision, left, full}; `goods` ist genau die Gutschrift. Was daheim nicht ins Lager passt (Grenze 12), wartet weiter im Hafenlager. Abfragen: `waiting_at(p, insel)`, `routes[insel].out` = gerade unterwegs.
- **Proviant (Mattis 19.12.2026):** Einmal je eigenem Zug 1 Brot ausgeben: Bei der nächsten Ankunft bringt jedes Schiff auf einem Seeweg 1 Rohstoff der angefahrenen Insel mehr (`provision_bonus`), bei mehreren den, von dem man am wenigsten hat. Keine Bauaktion. Regelkern: `can_provision`, `provision`, `provision_block`, `provision_gain`.
- **Segel (Mattis 20.12.2026):** 1 Tuch gibt einem Schiff auf einem Seeweg ein Segel, höchstens eins je Schiff, keine Bauaktion. Es bringt bei jeder Ankunft 1 Rohstoff der Insel mehr (`sail_yield`), bei mehreren den knappsten. Dritter Knopf in der Seekarte (H bzw. L2); ohne Auswahl nimmt er den gewählten Seeweg, sonst den nächsten ohne Segel. Regelkern: `sail_block`, `set_sail`.
- **Quader als Bauaktion (Mattis 20.12.2026):** Einmal je eigenem Zug 1 Quader ausgeben: sofort 1 Bauaktion mehr (`ashlar_builds`). Knopf neben den drei Punkten über der Leiste (X). Regelkern: `extra_build_block`, `extra_build`.
- **Ein Schiff kostet 3 Bretter** (vorher 2 Bretter und 1 Tuch): Tuch geht nur noch auf Wollfeldern. Wer daheim keine hat, käme sonst ohne Schiff nie an Wolle (Sackgasse in 52 von 200 Probepartien).
- **Zugabe:** +1 Ware, wenn die Ware zum Feld passt und dort ein eigenes Ertragsgebäude steht; einmal je Werkstatt und Zug.
- **Werkbank (Mattis 19.12.2026: „mit einem Blick verstehen“):** ein Fenster mit fünf Karten, eine je Ware (`scripts/archipel/a_workbench.gd`). Oben auf der Karte die Ware mit der Menge, die herauskommt (Zugabe eingerechnet), unten die Rohstoffe, die es kostet, dazu je Symbol der eigene Bestand. Einstieg über die Kachel „Werkbank“ in der Aktionsleiste oder per Klick auf eine eigene Werkstatt auf der Karte; beide rufen `open_workbench()` auf. Links/Rechts wählt die Karte, A oder Klick stellt sofort her (halten wiederholt), Y nimmt die letzte Herstellung zurück (bis zum Verlassen). Die Marken oben auf der Karte zeigen, wie oft diese Ware noch geht (`AGame.crafts_for`); ohne passende Werkstatt ist die Karte blass und trägt ein Werkstatt-Symbol. Unmögliches ist abgedunkelt, Fehlendes rot. Braucht die nächste Monument-Stufe eine Ware, steht ihr Bestand golden als „1/5“. Die Werkstatt wählt das Spiel (`AGame.craft_best`), zuerst eine mit offener Zugabe. Mit „Bewegung reduzieren“ entfallen die Flüge. Keine Erklärtexte im Fenster.
- **Computer** stellen zuerst her, was der nächsten Stufe fehlt, und nutzen vor dem Zugende die übrige Kraft; jede Herstellung erscheint kurz über der Werkstatt.
- **Computer-Stufen (23.12.2026):** Schwer spielt den vollen Plan (`scripts/archipel/a_bot.gd`). Mittel und Leicht zögern in manchen Zügen: Sobald ein Bau bezahlbar wäre, beenden sie den Zug (Mittel 50 %, Leicht 75 % der Züge, je Volk leicht angepasst) und zielen den Sturm grober. Weniger Bankhandel oder liegen gelassene Werkstattkraft trafen einzelne Völker stärker und wurden verworfen. Messung mit `tests/a_level_sim.gd` (1500 Partien): zu viert Leicht 7,7 %, Mittel 23,2 %, Schwer 45,9 % je Platz; zu dritt 12,7 / 32,5 / 54,8 %; bei vier Gleichen gewinnt jedes Volk 21–29 %.
- **Ein Lager:** Bezahlt wird immer aus dem Lager zu Hause. Was auf anderen Inseln entsteht, wartet im Hafenlager der Insel (höchstens 6) und kommt mit dem Seeweg (4 je Runde und Schiff).
- **Seekarte (Mattis 19.12.2026):** Der Eintrag „Schiffe“ ersetzt Schiff kaufen, Schiff einsetzen und Überfahrt. Die Kamera fährt senkrecht nach oben, zu jedem wählbaren Hafen läuft eine Linie: fest = eigener Seeweg, gestrichelt = neues Ziel. Ein Druck schickt das Schiff los, X baut eines, Y gibt 1 Brot als Proviant aus, H setzt ein Segel (die Marken zeigen dann „+n“). Regeln und Kosten sind unverändert; ein eingesetztes Schiff lässt sich weiterhin nicht auf einen anderen Seeweg umsetzen.
- **Seewege führen immer nach Hause.** Die Überfahrt darf von jedem eigenen Hafen starten (Inselhüpfen), das Schiff bleibt danach auf dem neuen Seeweg.
- **Nur der erste Hafen bringt ein Schiff mit.**
- **Nebel für alle gleich:** Was ein Spieler aufdeckt, sehen alle (ein Bildschirm). Ein Hafen deckt alles in seiner Reichweite auf. Wer eine Insel entdeckt, bekommt 1 Rohstoff.
- **Sturm überallhin (Mattis 19.12.2026):** Bei einer 7 darf der Sturm auf jedes Landfeld ohne Nebel, auch auf alle Heimatinseln samt der eigenen, nur nicht auf sein jetziges Feld (`storm_range` in `data/archipel.json`: 0 = überall, sonst größte Entfernung). Alle Heimatinseln sind von Anfang an aufgedeckt, die Auswahl verrät also nichts. LB/RB springen von Insel zu Insel. Computer nehmen ertragreiche Felder der Gegner, vorrangig des Führenden; wer schon im Sturm steht, zählt halb; nie freiwillig das eigene Feld.
- **Sturm nur für Felder (Mattis 19.12.2026):** Er sperrt keine Seewege mehr. Steht er 2 volle Runden auf derselben Heimatinsel (`storm_home_rounds`), zieht er von selbst zum Marktplatz; ein Versetzen innerhalb der Insel setzt die Zählung nicht zurück.
- **Handelsposten** stehen nicht auf einer Ecke, sondern gelten für die ganze fremde Heimatinsel; ihr Ertrag geht direkt ins Lager.
- **Lagergrenze 12 je Sorte** statt 12 insgesamt (die Monumente brauchen mehr).
- **Fleiß** gibt den Rohstoff, von dem man am wenigsten hat.
- **Ertragsanzeige:** Neben der Spielertafel steht genau das, was jetzt im Lager ankam. Was auf fremden Inseln wächst, steht am dortigen Hafen und kommt mit dem Schiff. Verfallenes (Lager voll, klassisch: Bank leer) ist blass und durchgestrichen. Quelle für Schild, Protokoll, „Seit deinem Zug“ und Statistik ist allein `scripts/archipel/a_gains.gd`; wer Güter auf neuem Weg vergibt, trägt das Ereignis dort ein (sonst schlägt `test_gains_archipel` an). Was nicht vom gewürfelten Feld kommt, steht in eigener Zeile mit kurzem Namen: „Fleiß“ und „Posten“ (Handelsposten), auf dem Schild wie im Protokoll (Mattis 22.12.2026, A-01). Rohstoffe gibt es nur für Felder, deren Zahl fällt; Stufe 3 bringt bei der Nachbarzahl nichts mehr (`level3_neighbor_yield` 0).
- **Handelsliga:** Bedingung der Stufe 2 ist ein Dorf auf der Hauptinsel (nicht zwingend am Marktplatz; dort ist nur Platz für drei Dörfer). Ihr Bankkurs ist 2:1.
- **Völker:** je ein bis zwei feste Vorteile statt Skilltree; keine Schriftrollen, keine aktiven Fähigkeiten, keine Meilensteine.
- **Sitzplatz-Ausgleich:** spätere Sitzplätze starten mit 1–2 Rohstoffen mehr (zu zweit keiner, zu dritt nur Platz 3 mit 2, zu viert Plätze 2–4 mit je 1; Stand 23.12.2026, gemessen mit je 400 Partien auf mehreren Seeds: zu zweit jedes Volk 48–53 % und Sitzplatz 50/50, zu dritt 30–35 %, zu viert 24–27 %).
- **Monument-Kosten** sind nach der Simulation angepasst (siehe `data/archipel.json`).
- **Nebel am Anfang:** Der Starthafen des Seefahrerbunds deckt nur die nahe See auf (3 Felder). Erst gebaute Häfen und Überfahrten zeigen die Ferne.
- **Handel nur mit dem Vorrat:** Marktplatz, Handelshafen und Händler ändern den Kurs. Handel zwischen Spielern kann der Regelkern, er hat aber noch keine Oberfläche.
- **Erklärung zu einem Gebäude** (`a_explain.gd`, Mattis 20.12.2026): Options/Menü bzw. + (Tastatur I) öffnet und schließt eine kleine Karte zur gewählten Kachel, zum gewählten Feld oder zum Gebäude unter der Maus. Create/Ansicht bzw. − ist immer die Pause; ist kein Gebäude gewählt, pausiert auch Options. Ein einzelner Joy-Con hat nur eine Mitteltaste: sie bleibt Pause, die Erklärung liegt auf dem Stickdruck. Im klassischen Spiel pausieren weiter beide Tasten. Bilder: `tools/erklaerung_shots.tscn`.
- **Abreißen (Mattis 20.12.2026):** Eigene Ertragsgebäude und Werkstätten lassen sich im eigenen Zug abreißen: eine Bauaktion, keine Erstattung, der Platz wird frei. Dörfer, Häfen, Monument, Wege und Handelsposten bleiben stehen. Bedienung: Erklärungskarte des eigenen Gebäudes öffnen (Maus darauf, oder Kachel „Gebäude ausbauen“ → Feld → Gebäude) und X bzw. den Knopf auf der Karte 0,9 Sekunden halten. Die Kachel „Ausbauen“ ist deshalb auch offen, wenn gerade kein Ausbau geht. Computer reißen nur ab, wenn eine nötige Werkstatt nirgends mehr Platz hat und sie im selben Zug folgen kann. Bild: `tools/erklaerung_shots.tscn -- --abreissen`.
- **Ein Spielstand** für den Testmodus (eigener Ordner), gespeichert wird zu jedem Zugbeginn und über das Pausemenü. Beim Fortsetzen spielen alle Menschen an dem Gerät, das geladen hat. Geschrieben wird wie bei den Speicherplätzen: erst `partie.json.tmp`, der vorige Stand wird `partie.json.bak`; eine beschädigte Datei oder eine aus einer neueren Spielversion wird nie überschrieben, sondern als `partie.json.broken` beiseitegelegt, und die Moduswahl sagt, was los ist. Im Stand stehen auch der gezogene, noch nicht gelandete Wurf und der Zufall des Computers: Neuladen bringt keinen neuen Wurf.
- **Siegtafel** ist einfach (Sieger und Monument); der Siegmoment davor ist der des klassischen Spiels, am Monument des Siegers (Seewege und Schiffe ruhen).
- **Würfeln und Ertrag** haben eine eigene, schlichte Anzeige (Marken fliegen zur Spielertafel), nicht die Ertragsfolge des heutigen Spiels.
- **Bilder und Töne:** nichts neu erzeugt (0 Higgsfield-Credits). Gebäude, Häfen, Schiffe und Monumente sind einfache Low-Poly-Formen aus Code; Dörfer, Wege, Landschaft und Töne stammen aus dem heutigen Spiel.

## Handelshafen der Hauptinsel

- Bei Spielbeginn liegt an einer zufälligen Küstenkante der Hauptinsel ein Handelshafen mit Steg und Schild wie im klassischen Spiel.
- Seine Art wird wie aus den 9 klassischen Häfen gezogen: 4 von 9 sind 3:1 beliebig, je 1 von 9 ist 2:1 für einen Rohstoff (`trade_port` in `data/archipel.json`).
- Wer ein Dorf an einer der beiden Ecken des Hafens hat, tauscht zu diesem Kurs (der günstigste Kurs gilt).
- Solange die Hauptinsel im Nebel liegt, ist auch der Hafen unsichtbar; beim Aufdecken meldet das Spiel ihn.
- Ort und Art hängen nur vom Seed ab (eigener Zufall, die übrige Karte bleibt je Seed gleich) und stehen im Spielstand.
- Computergegner werten die Hafen-Ecken beim Dorfbau etwas höher und tauschen zum Hafenkurs.
- Bild: `tools/hafen_shot.tscn`.

## Simulation vom 19.12.2026 (Seed 1; vorher = Stand nach „Sturm überallhin“)

| | 4 Spieler, 400 Partien | 3 Spieler, 60 | 2 Spieler, 60 |
| --- | --- | --- | --- |
| Siege Handelsliga | 23,8 → 26,5 % | 11,7 → 13,3 % | 33,3 → 18,3 % |
| Siege Bergvolk | 22,5 → 23,3 % | 38,3 → 31,7 % | 26,7 → 35,0 % |
| Siege Waldläufer | 31,0 → 27,8 % | 28,3 → 25,0 % | 33,3 → 33,3 % |
| Siege Seefahrerbund | 22,8 → 22,5 % | 21,7 → 30,0 % | 6,7 → 13,3 % |
| Runden im Schnitt | 23,0 → 21,2 | 32,1 → 29,6 | 51,5 → 48,0 |
| Sackgassen | 0 → 0 | 0 → 0 | 0 → 0 |

- Gegenprobe mit 4 Spielern, 400 Partien, Seed 7: 27,3 / 25,5 / 23,5 / 23,8 %, 21,2 Runden.
- Ohne Proviant (`provision_bonus` 0, Seed 1): 26,8 / 23,0 / 26,3 / 24,0 %, 21,3 Runden. Proviant entscheidet also keine Partie; die Computer nutzen ihn 4,8-mal je Partie.
- Sturm: höchstens 9 Züge am Stück auf derselben Heimatinsel (vorher 64); er zieht 2,5-mal je Partie von selbst zum Marktplatz.
- Je Zug gemessene Sackgassen (`dead_end_risks` in `tests/archipel_sim.gd`): nötige Ware nirgends mehr herstellbar (auch „alle Plätze voll ohne nötige Werkstatt“); nur über See erreichbar, aber kein Schiff möglich; kein Küstenplatz für das verlangte Dorf auf der Hauptinsel.
- **Monument-Kosten angeglichen:** Handelsliga Stufe 2 Tuch 3 → 2, Stufe 3 Tuch 3 → 2 und Quader 3 → 2; Bergvolk Stufe 3 Brot 3 → 2. Die übrigen Völker sind unverändert.

## Werte je Spielerzahl (19.12.2026)

Die Liste `tuning` in `data/archipel.json` legt für 2 und 3 Spieler Werte über die Grundwerte (`AGame.config_for`); zu viert gilt weiter alles wie oben. Eine laufende Partie zu zweit oder zu dritt rechnet nach dem Laden mit den neuen Werten. In der Lobby startet das Archipel ab 2 Plätzen, auch online (Gastgeber und ein Gast); das klassische Spiel bleibt bei 3 bis 4.

| | 2 Spieler | 3 Spieler | Grundwert (4 Spieler) |
| --- | --- | --- | --- |
| Startvorrat Holz / Lehm / Wolle / Korn / Stein | 9 / 9 / 6 / 6 / 6 | wie Grundwert | 3 / 3 / 1 / 2 / 1 |
| Fleiß: Würfe ohne Ertrag bis zum Rohstoff | 1 | 1 | 3 |
| Handelsliga Stufe 1 | 5 Bretter, 3 Ziegel | 5 Bretter, 4 Ziegel | 5 Bretter, 4 Ziegel |
| Handelsliga Stufe 2 | 2 Bretter, 2 Ziegel, 2 Brot | 2 Bretter, 2 Ziegel, 1 Tuch, 2 Brot | 2 Bretter, 2 Ziegel, 2 Tuch, 2 Brot |
| Handelsliga Stufe 3 | 3 Bretter, 3 Ziegel, 4 Brot | 3 Bretter, 3 Ziegel, 1 Tuch, 3 Brot, 1 Quader | 3 Bretter, 3 Ziegel, 1 Tuch, 3 Brot, 2 Quader |
| Bergvolk Stufe 2 | 4 Bretter, 5 Quader | 3 Bretter, 5 Quader | 3 Bretter, 5 Quader |
| Bergvolk Stufe 3 | 3 Brot, 11 Quader | 2 Brot, 12 Quader | 1 Brot, 12 Quader |
| Waldläufer Stufe 2 | 8 Bretter, 7 Tuch | 8 Bretter, 6 Tuch | 8 Bretter, 6 Tuch |
| Waldläufer Stufe 3 | 12 Bretter, 5 Brot, 4 Quader | 12 Bretter, 4 Brot, 3 Quader | 12 Bretter, 6 Brot, 4 Quader |
| Seefahrerbund Stufe 3 | 7 Tuch, 7 Quader | 8 Tuch, 8 Quader | 6 Tuch, 7 Quader |

Die Kosten sind der Stand vom 20.12. Stand 19.12., Siege je Teilnahme, je 400 Partien (vorher: Seed 1):

| | 2 Spieler vorher | Seed 1 | Seed 7 | 3 Spieler vorher | Seed 1 | Seed 7 |
| --- | --- | --- | --- | --- | --- | --- |
| Handelsliga | 35,4 % | 51,4 % | 51,0 % | 21,5 % | 36,2 % | 34,8 % |
| Bergvolk | 65,2 % | 48,5 % | 54,0 % | 39,5 % | 33,1 % | 34,4 % |
| Waldläufer | 71,6 % | 51,1 % | 48,5 % | 42,5 % | 31,4 % | 28,4 % |
| Seefahrerbund | 30,0 % | 49,0 % | 46,4 % | 30,8 % | 32,5 % | 35,9 % |
| Runden | 46,9 | 28,3 | 28,3 | 29,3 | 24,0 | 23,8 |

Keine Sackgasse. Zwei weitere Seeds (3 und 11) bleiben ebenfalls im Ziel: zu zweit 44–54 %, zu dritt 31–37 %. Die Tabelle darüber (19.12., 60 Partien) zeigt den Stand vor dieser Abstimmung und rechnet in Anteilen aller Partien.

## Schiffe in Runden, Segel und Quader (20.12.2026)

Verlauf: Schiffe in Runden, Segel und Proviant gibt es seit #270 nicht mehr.

Siege je Teilnahme in %, je 400 Partien; vorher = main nach #218.

| Spieler | Stand | Handelsliga | Bergvolk | Waldläufer | Seefahrerbund | Runden (längste) |
| --- | --- | --- | --- | --- | --- | --- |
| 4 | vorher, Seed 1 | 26,5 | 23,2 | 27,8 | 22,5 | 21,2 (31) |
| 4 | jetzt, Seed 1 | 26,0 | 26,8 | 24,2 | 23,0 | 20,6 (30) |
| 4 | jetzt, Seed 7 | 24,5 | 26,5 | 23,2 | 25,8 | 20,7 (28) |
| 4 | jetzt, Seed 23 | 29,2 | 23,2 | 25,2 | 22,2 | 20,5 (27) |
| 3 | vorher, Seed 1 | 36,2 | 33,1 | 31,4 | 32,5 | 24,0 (37) |
| 3 | jetzt, Seed 1 | 35,9 | 31,8 | 32,1 | 33,4 | 23,2 (34) |
| 3 | jetzt, Seed 7 | 34,8 | 30,5 | 30,0 | 38,3 | 22,9 (39) |
| 3 | jetzt, Seed 23 | 31,2 | 35,0 | 32,2 | 34,9 | 23,0 (36) |
| 2 | vorher, Seed 1 | 51,4 | 48,5 | 51,1 | 49,0 | 28,3 (45) |
| 2 | jetzt, Seed 1 | 44,8 | 49,0 | 56,8 | 50,0 | 27,3 (43) |
| 2 | jetzt, Seed 7 | 50,5 | 49,5 | 53,9 | 45,8 | 27,4 (43) |
| 2 | jetzt, Seed 23 | 44,1 | 52,3 | 54,8 | 48,5 | 27,5 (45) |

Keine Sackgasse. Nutzung je Partie (alle Spieler zusammen, Seed 1):

| Spieler | Güter über See | davon Segel | davon Proviant | Segel gesetzt | Proviant gegeben | Quader für Bauaktion | Züge, in denen alle Bauaktionen aufgebraucht sind |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 4 | 108,6 | 24,3 | 8,3 | 5,8 | 4,3 | 0,3 | 15 % |
| 3 | 97,4 | 24,1 | 10,5 | 5,2 | 4,4 | 0,2 | 13 % |
| 2 | 100,2 | 32,2 | 11,3 | 4,2 | 3,2 | 0,2 | 20 % |

Die Computer geben den Quader selten für eine Bauaktion aus, weil ihnen meist die Güter ausgehen und nicht die Bauaktionen.

Waren je Volk und Partie (vorher Seed 1, jetzt Seeds 1, 7 und 23):

| Spieler | Volk | Ware | vorher: hergestellt / genutzt außer Monument / übrig | jetzt: hergestellt / genutzt außer Monument / übrig |
|---|---|---|---|---|
| 4 | Handelsliga | Bretter | 12,0 / 6,6 / 1,3 | 11,6 / 6,2 / 1,2 |
| 4 | Handelsliga | Ziegel | 6,4 / 0,0 / 2,8 | 6,4 / 0,0 / 2,8 |
| 4 | Handelsliga | Tuch | 1,9 / 0,0 / 0,5 | 2,3 / 0,9 / 0,3 |
| 4 | Handelsliga | Brot | 2,6 / 0,3 / 0,6 | 2,4 / 0,3 / 0,5 |
| 4 | Handelsliga | Quader | 0,7 / 0,0 / 0,2 | 0,7 / 0,0 / 0,2 |
| 4 | Bergvolk | Bretter | 6,2 / 3,5 / 1,2 | 6,0 / 3,1 / 1,3 |
| 4 | Bergvolk | Ziegel | 7,4 / 3,3 / 0,5 | 7,2 / 3,0 / 0,5 |
| 4 | Bergvolk | Brot | 3,2 / 2,1 / 0,6 | 2,5 / 1,9 / 0,3 |
| 4 | Bergvolk | Quader | 14,4 / 0,0 / 7,1 | 14,4 / 0,1 / 6,7 |
| 4 | Waldläufer | Bretter | 26,5 / 8,3 / 4,1 | 25,3 / 9,5 / 3,7 |
| 4 | Waldläufer | Tuch | 4,9 / 0,0 / 1,1 | 7,4 / 3,0 / 1,4 |
| 4 | Waldläufer | Brot | 5,3 / 2,3 / 1,5 | 4,9 / 2,1 / 1,4 |
| 4 | Waldläufer | Quader | 2,1 / 0,0 / 1,3 | 2,4 / 0,1 / 1,3 |
| 4 | Seefahrerbund | Bretter | 10,1 / 4,2 / 1,4 | 9,9 / 4,2 / 1,5 |
| 4 | Seefahrerbund | Ziegel | 3,7 / 0,0 / 0,6 | 3,6 / 0,0 / 0,7 |
| 4 | Seefahrerbund | Tuch | 7,5 / 0,0 / 3,5 | 7,8 / 1,8 / 2,3 |
| 4 | Seefahrerbund | Quader | 3,9 / 0,0 / 2,4 | 3,7 / 0,1 / 2,0 |
| 3 | Handelsliga | Bretter | 15,9 / 9,4 / 1,2 | 14,6 / 8,8 / 1,1 |
| 3 | Handelsliga | Ziegel | 7,2 / 0,0 / 2,6 | 6,9 / 0,0 / 2,8 |
| 3 | Handelsliga | Tuch | 1,3 / 0,0 / 0,4 | 2,6 / 1,5 / 0,3 |
| 3 | Handelsliga | Brot | 3,3 / 0,5 / 0,7 | 3,0 / 0,5 / 0,6 |
| 3 | Handelsliga | Quader | 0,6 / 0,0 / 0,2 | 0,5 / 0,0 / 0,1 |
| 3 | Bergvolk | Bretter | 8,3 / 4,8 / 1,2 | 7,4 / 4,6 / 1,2 |
| 3 | Bergvolk | Ziegel | 7,7 / 3,6 / 0,3 | 7,7 / 3,5 / 0,3 |
| 3 | Bergvolk | Brot | 6,1 / 3,6 / 1,2 | 4,2 / 3,1 / 0,5 |
| 3 | Bergvolk | Quader | 14,8 / 0,0 / 6,0 | 14,7 / 0,1 / 6,1 |
| 3 | Waldläufer | Bretter | 28,8 / 11,6 / 3,1 | 28,5 / 12,1 / 3,3 |
| 3 | Waldläufer | Tuch | 4,7 / 0,0 / 1,1 | 7,6 / 3,4 / 1,0 |
| 3 | Waldläufer | Brot | 5,1 / 2,7 / 1,1 | 4,5 / 2,3 / 0,9 |
| 3 | Waldläufer | Quader | 2,1 / 0,0 / 1,2 | 2,1 / 0,1 / 1,1 |
| 3 | Seefahrerbund | Bretter | 10,7 / 4,7 / 1,3 | 10,5 / 4,6 / 1,2 |
| 3 | Seefahrerbund | Ziegel | 3,8 / 0,0 / 0,6 | 3,7 / 0,0 / 0,7 |
| 3 | Seefahrerbund | Tuch | 8,8 / 0,0 / 3,7 | 9,6 / 1,8 / 2,1 |
| 3 | Seefahrerbund | Quader | 4,3 / 0,0 / 2,0 | 4,8 / 0,1 / 1,9 |
| 2 | Handelsliga | Bretter | 20,5 / 12,8 / 1,2 | 19,9 / 12,9 / 1,1 |
| 2 | Handelsliga | Ziegel | 7,7 / 0,0 / 1,9 | 6,4 / 0,0 / 1,8 |
| 2 | Handelsliga | Brot | 3,9 / 0,0 / 0,5 | 3,5 / 0,0 / 0,5 |
| 2 | Bergvolk | Bretter | 12,3 / 8,8 / 1,0 | 11,9 / 8,4 / 1,1 |
| 2 | Bergvolk | Ziegel | 8,1 / 4,1 / 0,2 | 7,9 / 3,9 / 0,1 |
| 2 | Bergvolk | Brot | 6,4 / 3,7 / 0,7 | 5,6 / 3,6 / 0,5 |
| 2 | Bergvolk | Quader | 15,6 / 0,0 / 4,7 | 14,9 / 0,2 / 4,3 |
| 2 | Waldläufer | Bretter | 35,1 / 14,2 / 2,5 | 36,6 / 16,1 / 2,2 |
| 2 | Waldläufer | Tuch | 5,4 / 0,0 / 1,0 | 11,7 / 5,6 / 1,2 |
| 2 | Waldläufer | Brot | 6,9 / 3,2 / 1,1 | 6,9 / 3,4 / 0,7 |
| 2 | Waldläufer | Quader | 2,7 / 0,0 / 0,7 | 3,5 / 0,1 / 1,2 |
| 2 | Seefahrerbund | Bretter | 14,2 / 7,3 / 1,0 | 14,4 / 7,7 / 1,0 |
| 2 | Seefahrerbund | Ziegel | 3,9 / 0,0 / 0,1 | 3,9 / 0,0 / 0,3 |
| 2 | Seefahrerbund | Tuch | 9,0 / 0,0 / 2,9 | 12,2 / 3,0 / 2,2 |
| 2 | Seefahrerbund | Quader | 3,5 / 0,0 / 1,0 | 4,5 / 0,0 / 1,1 |

## Offen

- Die Computer bauen wenig aus (3 Ausbauten je Partie) und selten neue Dörfer über Land.
- Ein Mensch kann sich theoretisch festbauen, wenn er alle Plätze seiner passenden Felder anders belegt und kein neues Dorf mehr möglich ist. Den Computern passiert das nicht; ein Abriss eigener Gebäude würde es ganz ausschließen (Vorschlag, nicht gebaut).
- Sehr viele Schiffe vor einem Hafen können sich in der Anzeige verkeilen (`_test_fleet`, Karten 1, 3, 4, 5, 11). Das Spiel selbst rechnet davon unabhängig.
- Handel zwischen Spielern braucht noch eine Oberfläche.
- Die Lobby zeigt beim Volk noch die Vorteile des heutigen Spiels, nicht die des Archipels.
- Spieldauer mit Menschen ist noch nicht gemessen (Ziel 50–70 Minuten); die Computer brauchen etwa 22 Runden.
