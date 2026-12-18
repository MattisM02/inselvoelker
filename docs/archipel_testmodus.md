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

Aufruf: `godot --headless --audio-driver Dummy --path . -s res://tests/archipel_sim.gd -- 200 1 4`

## Mattis' Entscheidungen vom 18.12.

- Partie 50–70 Minuten ist in Ordnung.
- Dörfer und Handelsposten sind überall erlaubt, auch auf fremden Heimatinseln.
- Das Monument steht auf der eigenen Heimatinsel.
- Die Karte ist vernebelt; Häfen decken sie auf.

## Vereinfachungen gegenüber dem Konzept

- **Startaufstellung von selbst:** 2 Dörfer und 2 Wege stehen schon, eines davon an der Küste. Es gibt keine Setzrunde.
- **Mehr Startgebäude:** an jedem Startdorf 3 Gratis-Gebäude statt 1. Mit 1 Gebäude brachte eine ganze Runde oft nichts.
- **Fehlender Rohstoff getauscht:** Der Handelsliga fehlt Stein, dem Seefahrerbund Lehm (im Konzept umgekehrt). Ohne Lehm lässt sich nichts bauen; die Seefahrer können ihn mit Starthafen und Schiff sofort holen, die Handelsliga konnte das nicht. Jeder startet mit 2 Stück seines fehlenden Rohstoffs.
- **Werkstätten arbeiten am Zugende** statt nach dem Würfeln: Erst bauen, der Rest wird verarbeitet. Man kann sie anhalten.
- **Kurze Wege:** Die Werkstatt bekommt 1 Ware mehr, wenn sie im selben Feld wie ein eigenes passendes Produktionsgebäude steht.
- **Ein Lager:** Bezahlt wird immer aus dem Lager zu Hause. Was auf anderen Inseln entsteht, wartet im Hafenlager der Insel (höchstens 6) und kommt mit dem Seeweg (4 je Zug und Schiff).
- **Seewege führen immer nach Hause.** Die Überfahrt darf von jedem eigenen Hafen starten (Inselhüpfen), das Schiff bleibt danach auf dem neuen Seeweg.
- **Nur der erste Hafen bringt ein Schiff mit.**
- **Nebel für alle gleich:** Was ein Spieler aufdeckt, sehen alle (ein Bildschirm). Ein Hafen deckt alles in seiner Reichweite auf. Wer eine Insel entdeckt, bekommt 1 Rohstoff.
- **Handelsposten** stehen nicht auf einer Ecke, sondern gelten für die ganze fremde Heimatinsel; ihr Ertrag geht direkt ins Lager.
- **Lagergrenze 12 je Sorte** statt 12 insgesamt (die Monumente brauchen mehr).
- **Fleiß** gibt den Rohstoff, von dem man am wenigsten hat.
- **Handelsliga:** Bedingung der Stufe 2 ist ein Dorf auf der Hauptinsel (nicht zwingend am Marktplatz; dort ist nur Platz für drei Dörfer). Ihr Bankkurs ist 2:1.
- **Völker:** je ein bis zwei feste Vorteile statt Skilltree; keine Schriftrollen, keine aktiven Fähigkeiten, keine Meilensteine.
- **Sitzplatz-Ausgleich:** spätere Sitzplätze starten mit 1–2 Rohstoffen mehr.
- **Monument-Kosten** sind nach der Simulation angepasst (siehe `data/archipel.json`).

## Simulation (4 Computer, 200 Partien, Seed 1)

| Volk | Siege |
| --- | --- |
| Handelsliga | 29,0 % |
| Bergvolk | 22,0 % |
| Waldläufer | 25,5 % |
| Seefahrerbund | 23,5 % |

- Länge: im Schnitt 22 Runden (89 Züge), kürzeste 15, längste 33 Runden.
- Keine Sackgasse in 200 Partien zu viert, 60 zu dritt und 60 zu zweit. Auch für sich allein vollendet jedes Volk sein Monument.
- Siege je Sitzplatz: 48 / 44 / 50 / 58.
- Je Partie im Schnitt 9 Seewege, 6 Handelsposten, 36 Produktionsgebäude, 18 Werkstätten, 3 Ausbauten.
- Zu zweit und zu dritt enden die Partien ebenfalls, die Völker sind dort aber noch ungleich (nicht abgestimmt).

## Offen

- Abstimmung für 2 und 3 Spieler.
- Die Computer bauen wenig aus (3 Ausbauten je Partie) und selten neue Dörfer über Land.
