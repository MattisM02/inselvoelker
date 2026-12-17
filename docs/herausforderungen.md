# Herausforderungen – Vorschlag (nicht gebaut)

Stand 18.12.2026, zu Punkt 9 im Spielerlebnis-Bericht. Mattis entscheidet, ob und wann das gebaut wird.

## Idee

Zehn feste Partien für einen Menschen gegen Computer. Jede hat eine feste Insel, eine Sonderregel und ein Ziel. So gibt es nach den ersten freien Partien einen Grund weiterzuspielen, und jedes Volk wird einmal gebraucht.

- **Ablauf:** Auswahl als Liste mit Bild der Insel, Regel und Ziel. Nach der Partie die normale Siegtafel mit „Nochmal“.
- **Wertung:** bis zu drei Sterne: gewonnen · in höchstens N Runden · Zusatzziel. Das beste Ergebnis bleibt gespeichert.
- **Freischaltung:** die ersten drei sind offen, danach öffnet jeder Sieg die nächste. Niemand soll festhängen: nach drei Niederlagen öffnet sich die nächste trotzdem.

## Die zehn Partien

Die Rundenzahlen sind Startwerte. Sie müssen vor dem Bau mit der Simulation geprüft werden.

| Nr. | Name | Volk | Gegner | Sonderregel | Zusatzziel (3. Stern) |
| --- | --- | --- | --- | --- | --- |
| 1 | Ruhige Bucht | frei | 2 × Leicht | keine 7: der Wurf wird wiederholt | 3 Städte |
| 2 | Markttag | Handelsliga | 2 × Mittel | Banktausch für alle 3:1 | 8 Banktausche |
| 3 | Tiefer Stollen | Bergvolk | 2 × Mittel | nur 2 Gebirge auf der Insel | 4 Städte |
| 4 | Der lange Weg | Waldläufer | 3 × Mittel | Längster Handelsweg zählt 3 Punkte | Weg aus 10 Straßen |
| 5 | Sturmsaison | frei | 3 × Mittel | der Sturm zieht jede Runde von selbst weiter | nie abwerfen |
| 6 | Hafenrecht | Seefahrerbund | 3 × Mittel | kein Banktausch ohne Hafen | 3 Häfen |
| 7 | Karge Insel | frei | 3 × Mittel | zwei Wüsten mehr | ohne Entwicklungskarte |
| 8 | Wettlauf | frei | 3 × Schwer | Ziel sind 8 statt 10 Punkte | 2 Punkte Vorsprung |
| 9 | Rückstand | frei | 3 × Mittel | die Computer starten mit einer Stadt | Stärkste Wache |
| 10 | Um die Krone | frei | 3 × Schwer | Ziel sind 12 Punkte, großes Brett | beide Titel |

## Was dafür nötig ist

- **Schon da:** fester Seed je Insel, Computerstufen, Werte je Partie aus `data/balance.json`, Siegtafel, Speicherort neben der Statistik.
- **Nur andere Werte (2, 4, 8, 10):** eine Datei `data/challenges.json`, deren Einträge die Spielwerte überschreiben.
- **Neue Regeln im Spielkern (1, 3, 5, 6, 7, 9):** kleine Schalter in `game.gd` und `hex_board.gd`, jeweils mit Test. Die Computer müssen Regel 5 und 6 kennen.
- **Oberfläche:** Auswahlseite, Sterne, Regel beim Start und im Pausemenü.
- **Prüfung:** je Partie 500 Simulationen. Ein Bot der Stufe Mittel sollte zwischen 60 % (Nr. 1) und 15 % (Nr. 10) gewinnen.
- **Credits:** keine.

## Empfehlung

Zuerst 2, 4, 8 und 10 bauen, weil sie ohne neue Regeln auskommen, und damit prüfen, ob der Modus Spaß macht. Den Rest danach.

## Offene Entscheidungen für Mattis

1. Soll es den Modus geben, und vor oder nach der Veröffentlichung?
2. Wo steht er? Vorschlag: auf der Tafel „Neues Spiel“, damit das Hauptmenü unverändert bleibt.
3. Dazu eigene Erfolge, z. B. „Alle Herausforderungen gewonnen“?
