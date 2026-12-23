# Feste Reihenfolge bei gleichzeitigen Fähigkeiten und Spielende

Stand 23.12.2026 (Paket „Randfälle Spielende“). Wo mehrere Regeln, Völker oder Karten im selben Moment
greifen, gilt diese Reihenfolge. Wo das Regelwerk nichts sagte, ist die gängige Brettspiel-Konvention
übernommen. Tests: `tests/run_tests.gd` (`test_simultaneous_order`, `test_win_waiting_out_of_turn`,
`test_win_only_in_own_turn`, `test_archipel_win_only_own_turn`, `test_board_fair_many_seeds`,
`test_archipel_board_fair_many_seeds`).

## Grundregel

1. Wer am Zug ist, zuerst; danach die anderen in Zugreihenfolge (nach dem Startwurf, nicht nach Sitzplatz).
   Code: `Game.players_from(active)`.
2. Regel des Spiels vor Fähigkeit des Volks: Erst steht fest, was passiert (z. B. „die Bank reicht nicht“),
   dann wirken Volksvorteile innerhalb dieses Ergebnisses.
3. Es kann nur gewinnen, wer am Zug ist (siehe unten).

## Klassisches Spiel: alle Paare

| Was trifft zusammen | Regel |
| --- | --- |
| 7 gewürfelt, mehrere müssen abwerfen | Der Würfelnde zuerst, dann in Zugreihenfolge. Jeder mit seiner Grenze: Handelsliga ab 7 Karten, Seefahrerbund ab 11, sonst ab 8. Online darf zuerst abwerfen, wer schon bereit ist (nur die Anzeige wartet nicht). |
| Bank reicht nicht für alle, die einen Rohstoff bekommen | Niemand bekommt diesen Rohstoff; bekommt ihn nur ein Spieler, erhält er den Rest der Bank. Das gilt auch für den Waldläufer auf dem Sturmfeld (sein Vorteil zählt als normaler Anspruch). |
| Waldläufer und Sturm | Feld mit Sturm liefert dem Waldläufer 1 Karte je Gebäude (auch bei einer Stadt), allen anderen nichts. |
| Handelsliga 3:1 bzw. Bergvolk 6:1 und Hafen | Es gilt immer der beste Kurs: Hafen 3:1 hilft dem Bergvolk, Hafen 2:1 schlägt den 3:1 der Handelsliga. |
| Seefahrerbund: Hafen über Straße | Zusätzlich zu Gebäuden; der beste Kurs gilt wie oben. |
| Kaperfahrt und verdeckte Siegpunkte | Ziel ist nur, wer mehr *sichtbare* Siegpunkte hat und mindestens 1 Karte. Verdeckte Siegpunktkarten werden nie verraten. |
| Volksfähigkeit und Entwicklungskarte im selben Zug | Beides erlaubt (je höchstens 1). Nicht ineinander: Während Gratis-Straßen (Wegebau oder Pfadfinder) ruht beides, die Fähigkeit sagt „Erst die Gratis-Straßen bauen.“ |
| Tiefer Stollen bzw. Fund, Bank leer | Stollen gesperrt mit Hinweis „Die Bank hat kein Erz mehr.“; Fund nur mit Rohstoffen, die die Bank hat; Stollen Stufe 2 gibt, was die Bank noch hat. |
| Handelsmonopol | Alle anderen geben gleichzeitig; Reihenfolge spielt keine Rolle. |
| Wächter bringt Stärkste Wache und damit das Siegziel | Sofort gewonnen, der Sturm wird dann nicht mehr versetzt. |
| Längster Handelsweg: Gleichstand | Der bisherige Halter behält ihn. Wird sein Weg unterbrochen und andere liegen gleichauf, hat ihn niemand. |
| Stärkste Wache: Gleichstand | Der bisherige Halter behält sie; erst wer mehr Wächter hat, übernimmt. |

## Sieg nur im eigenen Zug

- Klassisch: Geprüft wird nach jeder eigenen Aktion und zu Beginn jedes Zugs (vor dem Würfeln), immer nur für den Spieler am Zug. Gilt für das eingestellte Siegziel aus der Lobby (#283) und online gleich (der Host prüft).
- Erreicht jemand das Ziel außerhalb seines Zugs (z. B. weil ein anderer den Längsten Handelsweg verliert), steht im Protokoll: „X hat N Siegpunkte – Sieg erst zu Beginn des eigenen Zugs.“ Das erscheint nur bei sichtbaren Punkten, damit keine verdeckte Siegpunktkarte verraten wird.
- Erreichen mehrere das Ziel außerhalb ihres Zugs, gewinnt, wer als Nächster am Zug ist.
- Archipel: Gewonnen hat, wer sein Monument fertig baut; bauen kann nur, wer am Zug ist.

## Archipel

| Was trifft zusammen | Regel |
| --- | --- |
| Ertrag mehrerer Spieler | Jeder hat sein eigenes Lager, es gibt keine gemeinsame Bank: keine Konkurrenz. Volle Lager nehmen nur, was passt. |
| Waldläufer und Sturm | Seine Bauten ernten im Sturm voll (samt Holzvorteil). Handelsposten auf dem Sturmfeld bringen niemandem etwas, auch dem Waldläufer nicht (der Vorteil gilt für Bauten). |
| Handelsliga-Posten | Doppelter Ertrag gilt nur für ihre eigenen Posten. |

## Faires Startbrett

- Klassisch, alle Brettgrößen: 6 und 8 nie nebeneinander, gleiche Zahlen nie nebeneinander, höchstens 2 gleiche Landschaften zusammenhängend, jeder Rohstoff mit genug Ertrag (`min_resource_pip_share`). Geprüft über 10 000 Seeds (Standard) und je über 800–1 500 Seeds (groß, sehr groß) im Testlauf.
- Archipel, 2–4 Spieler: Auf der Hauptinsel 6/8 und gleiche Zahlen nie nebeneinander; Heimatinseln haben fünf verschiedene Zahlen ohne 6 und 8.
- Startreihenfolge klassisch: Startwurf, dann Schlangenreihenfolge beim Aufbau. Archipel: Sitzplatz-Bonus gleicht den Nachteil später Startplätze aus (`start.seat_bonus` in `data/archipel.json`).
