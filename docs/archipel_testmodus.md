# Archipel (Testmodus) – Stand und Vereinfachungen

18.12.2026 · Umsetzung von [inselvoelker_2_0.md](inselvoelker_2_0.md) (Fassung 3) als zusätzlicher Modus. Das heutige Spiel bleibt unverändert. Ziel: testen, ob es Spaß macht.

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
| Gebäude, Häfen, Schiffe, Nebel | `scripts/archipel/a_extras.gd`, Formen in `a_models.gd` |
| Seekarte (Schiffe, Seewege, Überfahrt von oben) | `scripts/archipel/a_seamap.gd` (`open(zurück)`), Marken in `a_seamap_marks.gd` |
| Spielstand | `scripts/archipel/a_save.gd` (Ordner `saves/archipel`) |
| Test des Bildschirms | `tests/archipel_screen_test.tscn` |
| Bilder | `tools/archipel_shots.tscn` (braucht ein Fenster) |
| Bilder der Werkbank | `tools/werkbank_shots.tscn` (braucht ein Fenster; `--text=130`, `--lang=en`) |

## So startet man

Hauptmenü → „Neues Spiel“ → Zeile „Modus“ auf „Archipel (Test)“ → Weiter → Lobby wie gewohnt. Voreingestellt bleibt „Klassisch“. Liegt eine gespeicherte Archipel-Partie vor, bietet die Zeile „Modus“ zusätzlich „Archipel fortsetzen“.

Aufruf: `godot --headless --audio-driver Dummy --path . -s res://tests/archipel_sim.gd -- 200 1 4`

## Mattis' Entscheidungen vom 18.12.

- Partie 50–70 Minuten ist in Ordnung.
- Dörfer und Handelsposten sind überall erlaubt, auch auf fremden Heimatinseln.
- Das Monument steht auf der eigenen Heimatinsel: auf einer festen Landzunge an der Nordküste, dahinter liegt nur Meer. Die Baustelle (Fundament, Gerüst, Baustoff, Fahne) ist ab Spielbeginn zu sehen und wächst mit jeder Stufe (`scripts/archipel/a_monument_site.gd`). Im eigenen Zug springt ein Klick auf die eigene Baustelle zur Monument-Kachel der Leiste; ist die Kachel gewählt, leuchtet die Baustelle (Mattis 19.12.2026).
- Die Karte ist vernebelt; Häfen decken sie auf.
- Auf der Hauptinsel liegt ein zufälliger Handelshafen (siehe unten).

## Vereinfachungen gegenüber dem Konzept

- **Startaufstellung von selbst:** 2 Dörfer und 2 Wege stehen schon, eines davon an der Küste. Es gibt keine Setzrunde.
- **Mehr Startgebäude:** an jedem Startdorf 3 Gratis-Gebäude statt 1. Mit 1 Gebäude brachte eine ganze Runde oft nichts.
- **Fehlender Rohstoff getauscht:** Der Handelsliga fehlt Stein, dem Seefahrerbund Lehm (im Konzept umgekehrt). Ohne Lehm lässt sich nichts bauen; die Seefahrer können ihn mit Starthafen und Schiff sofort holen, die Handelsliga konnte das nicht. Jeder startet mit 2 Stück seines fehlenden Rohstoffs.
- **Herstellen von Hand (Mattis 19.12.2026):** Werkstätten arbeiten nicht mehr von selbst. Im eigenen Zug stellt der Spieler an der Werkbank Waren her: 2 Rohstoffe werden 1 Ware, ohne Bauaktion, sofort nutzbar (Monument, Ausbau, Schiff). Je Werkstatt und Zug so viele Herstellungen wie ihre Stufe (`workshop_capacity`); nicht genutzte Kraft verfällt.
- **Jede Werkstatt stellt jede Ware her** (`workshop_universal` in `data/archipel.json`; aus = jede Werkstatt nur die beim Bau gewählte Ware). Die Waren-Wahl beim Bau entfällt, alte Spielstände mit fester Ware laden und werden zu Werkstätten für alles.
- **Zugabe:** +1 Ware, wenn die Ware zum Feld passt und dort ein eigenes Ertragsgebäude steht; einmal je Werkstatt und Zug.
- **Werkbank (Mattis 19.12.2026: „mit einem Blick verstehen“):** ein Fenster mit fünf Karten, eine je Ware (`scripts/archipel/a_workbench.gd`). Oben auf der Karte die Ware mit der Menge, die herauskommt (Zugabe eingerechnet), unten die Rohstoffe, die es kostet, dazu je Symbol der eigene Bestand. Einstieg über die Kachel „Werkbank“ in der Aktionsleiste oder per Klick auf eine eigene Werkstatt auf der Karte; beide rufen `open_workbench()` auf. Links/Rechts wählt die Karte, A oder Klick stellt sofort her (halten wiederholt), Y nimmt die letzte Herstellung zurück (bis zum Verlassen). Die Marken oben auf der Karte zeigen, wie oft diese Ware noch geht (`AGame.crafts_for`); ohne passende Werkstatt ist die Karte blass und trägt ein Werkstatt-Symbol. Unmögliches ist abgedunkelt, Fehlendes rot. Braucht die nächste Monument-Stufe eine Ware, steht ihr Bestand golden als „1/5“. Die Werkstatt wählt das Spiel (`AGame.craft_best`): Zugaben gehen nicht durch die Reihenfolge verloren. Mit „Bewegung reduzieren“ entfallen die Flüge. Keine Erklärtexte im Fenster.
- **Computer** stellen zuerst her, was der nächsten Stufe fehlt, und nutzen vor dem Zugende die übrige Kraft; jede Herstellung erscheint kurz über der Werkstatt.
- **Ein Lager:** Bezahlt wird immer aus dem Lager zu Hause. Was auf anderen Inseln entsteht, wartet im Hafenlager der Insel (höchstens 6) und kommt mit dem Seeweg (4 je Zug und Schiff).
- **Seekarte (Mattis 19.12.2026):** Der Eintrag „Schiffe“ ersetzt Schiff kaufen, Schiff einsetzen und Überfahrt. Die Kamera fährt senkrecht nach oben, zu jedem wählbaren Hafen läuft eine Linie: fest = eigener Seeweg, gestrichelt = neues Ziel, rot und stehend = Sturm. Ein Druck schickt das Schiff los, X baut eines. Regeln und Kosten sind unverändert; ein eingesetztes Schiff lässt sich weiterhin nicht auf einen anderen Seeweg umsetzen.
- **Seewege führen immer nach Hause.** Die Überfahrt darf von jedem eigenen Hafen starten (Inselhüpfen), das Schiff bleibt danach auf dem neuen Seeweg.
- **Nur der erste Hafen bringt ein Schiff mit.**
- **Nebel für alle gleich:** Was ein Spieler aufdeckt, sehen alle (ein Bildschirm). Ein Hafen deckt alles in seiner Reichweite auf. Wer eine Insel entdeckt, bekommt 1 Rohstoff.
- **Sturm überallhin (Mattis 19.12.2026):** Bei einer 7 darf der Sturm auf jedes Feld ohne Nebel, auch auf alle Heimatinseln samt der eigenen und aufs Meer, nur nicht auf sein jetziges Feld (`storm_range` in `data/archipel.json`: 0 = überall, sonst größte Entfernung). Alle Heimatinseln sind von Anfang an aufgedeckt, die Auswahl verrät also nichts. LB/RB springen von Insel zu Insel. Computer nehmen ertragreiche Felder der Gegner, vorrangig des Führenden; wer schon im Sturm steht, zählt halb; nie freiwillig das eigene Feld.
- **Handelsposten** stehen nicht auf einer Ecke, sondern gelten für die ganze fremde Heimatinsel; ihr Ertrag geht direkt ins Lager.
- **Lagergrenze 12 je Sorte** statt 12 insgesamt (die Monumente brauchen mehr).
- **Fleiß** gibt den Rohstoff, von dem man am wenigsten hat.
- **Handelsliga:** Bedingung der Stufe 2 ist ein Dorf auf der Hauptinsel (nicht zwingend am Marktplatz; dort ist nur Platz für drei Dörfer). Ihr Bankkurs ist 2:1.
- **Völker:** je ein bis zwei feste Vorteile statt Skilltree; keine Schriftrollen, keine aktiven Fähigkeiten, keine Meilensteine.
- **Sitzplatz-Ausgleich:** spätere Sitzplätze starten mit 1–2 Rohstoffen mehr.
- **Monument-Kosten** sind nach der Simulation angepasst (siehe `data/archipel.json`).
- **Nebel am Anfang:** Der Starthafen des Seefahrerbunds deckt nur die nahe See auf (3 Felder). Erst gebaute Häfen und Überfahrten zeigen die Ferne.
- **Handel nur mit dem Vorrat:** Marktplatz, Handelshafen und Händler ändern den Kurs. Handel zwischen Spielern kann der Regelkern, er hat aber noch keine Oberfläche.
- **Ein Spielstand** für den Testmodus (eigener Ordner), gespeichert wird zu jedem Zugbeginn und über das Pausemenü. Beim Fortsetzen spielen alle Menschen an dem Gerät, das geladen hat.
- **Siegtafel** ist einfach (Sieger und Monument); die Siegfeier davor ist die des heutigen Spiels.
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

## Simulation (4 Computer, je 200 Partien, Herstellen von Hand)

| Volk | Seed 1 | Seed 7 | vorher (Seed 1, 400 Partien, Werkstätten von selbst) |
| --- | --- | --- | --- |
| Handelsliga | 18,5 % | 21,5 % | 29,8 % |
| Bergvolk | 34,0 % | 27,5 % | 16,5 % |
| Waldläufer | 28,5 % | 32,0 % | 32,5 % |
| Seefahrerbund | 19,0 % | 19,0 % | 21,3 % |

- 400 Partien mit Seed 1: 20,5 / 29,8 / 31,5 / 18,3 % (Spanne 13 Punkte, vorher 16).
- Länge: im Schnitt 22 Runden (89 Züge), kürzeste 15, längste 31 Runden; vorher 22,1.
- Keine Sackgasse in 400 Partien zu viert, 60 zu dritt und 60 zu zweit.
- Die Simulation misst zwei mögliche Sackgassen am Ende jedes Zugs (`dead_end_risks` in `tests/archipel_sim.gd`): „keine Werkstatt und kein freier Bauplatz an den eigenen Feldern“ und „Stufe verlangt ein Dorf auf der Hauptinsel, dort ist keine Küsten-Ecke mehr frei“. Beides kam in keiner Partie vor.
- Siege je Sitzplatz: 46 / 49 / 48 / 57 (Seed 1), 49 / 56 / 45 / 50 (Seed 7).
- Je Partie im Schnitt 7 Seewege, 5 Handelsposten, 35 Produktionsgebäude, 11 Werkstätten (vorher 17, weil jede alles herstellt), 2 Ausbauten, 89 Herstellungen von Hand.
- **Monument-Kosten angeglichen**, weil Werkstätten für alles Völkern mit wenigen Warenarten mehr nützen: Bergfried Stufe 3 Quader 10 → 12, Baumhalle Stufe 3 Bretter 10 → 12, Leuchtturm Stufe 3 Quader 9 → 7. Mehr als 12 je Ware geht nicht (Lagergrenze).
- Zu zweit und zu dritt enden die Partien ebenfalls, die Völker sind dort aber noch ungleich (nicht abgestimmt).

## Sturm überallhin: Simulation vorher/nachher (19.12.2026, Seed 1)

| | 4 Spieler, 400 Partien | 3 Spieler, 60 | 2 Spieler, 60 |
| --- | --- | --- | --- |
| Siege Handelsliga | 20,5 → 23,8 % | 13,3 → 11,7 % | 35,0 → 33,3 % |
| Siege Bergvolk | 29,8 → 22,5 % | 40,0 → 38,3 % | 26,7 → 26,7 % |
| Siege Waldläufer | 31,5 → 31,0 % | 26,7 → 28,3 % | 31,7 → 33,3 % |
| Siege Seefahrerbund | 18,3 → 22,8 % | 20,0 → 21,7 % | 6,7 → 6,7 % |
| Runden im Schnitt | 22,3 → 23,0 | 31,3 → 32,1 | 50,0 → 51,5 |
| Sackgassen | 0 → 0 | 0 → 0 | 0 → 0 |
| Sturm geht auf eine Heimatinsel | 14 → 64 % | 15 → 56 % | 9 → 46 % |
| Heimatinsel am Stück im Sturm, Schnitt | 13,1 → 6,1 Züge | 13,6 → 6,2 | 8,6 → 7,6 |
| … 95 % der Fälle höchstens | 39 → 17 Züge | 41 → 17 | 27 → 21 |
| … längster Fall | 74 → 64 Züge | 61 → 41 | 31 → 47 |

Gesperrt ist immer nur das eine Feld unter dem Sturm, nicht die ganze Insel; dasselbe Heimatfeld lag höchstens 42 Züge am Stück im Sturm (vorher 44). Gezählt sind Züge aller Spieler.

## Offen

- Abstimmung für 2 und 3 Spieler.
- Die Computer bauen wenig aus (3 Ausbauten je Partie) und selten neue Dörfer über Land.
- Handelsliga und Seefahrerbund gewinnen etwas seltener als Bergvolk und Waldläufer (19–21 % gegen 28–34 %).
- Handel zwischen Spielern braucht noch eine Oberfläche.
- Die Lobby zeigt beim Volk noch die Vorteile des heutigen Spiels, nicht die des Archipels.
- Spieldauer mit Menschen ist noch nicht gemessen (Ziel 50–70 Minuten); die Computer brauchen etwa 22 Runden.
