# Mutationstests und Regel-Invarianten

Stand 24.12.2026. Ziel: Lücken in den Regeltests finden, indem absichtlich Fehler in die Spiellogik eingebaut werden,
und Regeln prüfen, die in jeder Lage gelten müssen.

## Mutationstests (`tools/mutation.py`)

```
python tools/mutation.py --n=160 --seed=1 --jobs=2 --out=tests/mutation_vorher.json   # Stichprobe messen
python tools/mutation.py --wieder=tests/mutation_vorher.json --jobs=2                 # Überlebende erneut prüfen
python tools/mutation.py --list                                                        # nur anzeigen
```

- Ziele: `scripts/core/game.gd`, `hex_board.gd`, `player_state.gd`, `res.gd` (klassisch) und `scripts/archipel/a_game.gd`.
- Operatoren: Vergleich umdrehen (`<`↔`<=`, `==`↔`!=` …), `+`↔`-`, `+=`↔`-=`, Zahl ±1, Bedingung negieren,
  `and`↔`or`, `not` streichen, `true`↔`false`, `mini`↔`maxi`, Zeile streichen. Rund 4.200 mögliche Mutationen;
  ein fester Zufall wählt eine über Dateien und Operatoren gestreute Stichprobe (höchstens eine je Zeile).
- Jede Mutation läuft in einer eigenen Projektkopie (höchstens 2 Godot-Prozesse) mit den schnellen Regeltests der
  Datei (`run_tests.gd --failfast --only=…`, `archipel_tests.gd --failfast --only=…`, `invarianten.gd --kurz`).
  Fehlschlag oder Zeitüberschreitung = getötet; kompiliert sie nicht, zählt sie nicht mit.
- `EQUIVALENT` in `tools/mutation.py` listet von Hand geprüfte gleichwertige Mutationen mit Begründung.

### Ergebnis (Stichprobe 160, Seed 1; 3 kompilierten nicht)

| Datei | Mutationen | vorher getötet | nachher getötet |
| --- | --- | --- | --- |
| game.gd | 72 | 55 (76 %) | 71 (99 %) |
| hex_board.gd | 19 | 8 (42 %) | 13 (68 %) |
| player_state.gd | 9 | 5 (56 %) | 8 (89 %) |
| res.gd | 7 | 6 (86 %) | 7 (100 %) |
| a_game.gd | 50 | 28 (56 %) | 43 (86 %) |
| **Gesamt** | **157** | **102 (65,0 %)** | **142 (90,4 %)** |

Ohne die 9 gleichwertigen Mutationen: 142 von 148 (95,9 %). Übrig, nicht gleichwertig (6): Start-Dorfpaar im
Archipel (`range(i + 2)`, findet in 120 geprüften Aufstellungen trotzdem ein gleich gutes Paar), Seeweg mit Ecke -1
(negativer Index), Sturm auf Feld 0 beim Laden (Feld 0 ist im Archipel Meer), Gleichstand-Reihenfolge in
`derive_terrain`, und zwei Stellen der Zahlenverteilung, die die Schlussprüfung von selbst ausgleicht.

Die neuen Tests stehen in `tests/regel_luecken.gd` (aus `run_tests.gd`: `test_regel_luecken`).

## Invarianten (`tests/invarianten.gd`)

```
godot --headless --audio-driver Dummy --path . -s res://tests/invarianten.gd -- [--partien=2000] [--kurz] [--nur=klassisch|archipel] [--partie=N]
```

Zufallspartien mit Computern aller Stufen, dazu in 25 % der Schritte ein Zufallsspieler, der beliebige (meist
unzulässige) Aktionen versucht. Klassisch über alle Brettgrößen, 3 und 4 Spieler, gemischte Völker, mit und ohne
Startwurf; Archipel mit 2–4 Spielern. Geprüft nach jedem Schritt: Rohstoff- und Kartenerhaltung, Figurenvorrat,
Siegpunkte = Summe der Quellen, Längster Handelsweg (eigene Wegsuche) und Stärkste Wache, Bauabstände und Anschluss,
Sturm auf genau einem Landfeld, Handel und Bankhandel im Gleichgewicht, Abwurf bei der 7, abgelehnte Aktionen ändern
nichts; in jedem Zug Speichern/Laden mit gleicher Prüfsumme, an je 3 Zügen 40 Schritte identischer Fortgang.
`run_tests.gd` führt eine kurze Fassung aus (`test_invarianten_kurz`).

Lange Runde: 2.000 klassische Partien (931.399 Schritte, 157.498 Speicherproben, 5.798 Fortsetzungen, 196.455
abgelehnte Aktionen) und 1.000 Archipel-Partien (304.283 Schritte, 51.875 Speicherproben, 1.849 Fortsetzungen).
Gefunden: ein Gegner, der während der Opferwahl nach dem Sturm ausstieg, blieb ohne Karten wählbar (behoben in
`Game.leave`).
