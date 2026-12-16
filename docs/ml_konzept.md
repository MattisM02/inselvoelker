# ML-Konzept: Bots trainieren und Völker ausbalancieren

Freigegeben von Mattis. Ziel: Die Balancing-Messung soll nicht an Bot-Schwächen hängen. Jedes Volk
wird von einem Bot gespielt, der nahe an seiner besten Strategie spielt. Erst dann sind Siegquoten
ein faires Maß für die Stärke der Völker.

Die Stufen laufen nacheinander. Jede Stufe bekommt einen eigenen Pull Request.

## Stufe 1: Evolution der Bot-Gewichte

- Der Heuristik-Bot (`scripts/ai/bot.gd`) bewertet Bauplätze, Häfen, Straßen, Sturmziele, Handel,
  Entwicklungskarten und die Volksfähigkeit mit Gewichten. Jedes Volk hat einen eigenen
  Gewichtsvektor (`WEIGHT_SPEC`: Standard, Untergrenze, Obergrenze).
- Die trainierten Werte stehen in `data/bot_weights.json`. Fehlt die Datei, spielt der Bot wie vorher.
- `tests/evolve.gd` trainiert per Co-Evolution. Je Runde und Volk werden die Eltern-Gewichte mutiert.
  Jeder Kandidat spielt dieselben Partien (feste Seeds, zufällige Sitzplätze). Die anderen Völker
  spielen dabei mit ihren aktuell besten Gewichten.
- **Belohnung: Siegquote des Volkes.**
- Gegen Zufallstreffer: Der beste Kandidat wird nur übernommen, wenn er auch auf frischen Partien
  besser ist als die Eltern.
- Fortschritt und Zwischenstand liegen in `user://evolve/` (Log und `state.json`). Ein abgebrochener
  Lauf setzt dort wieder an.

## Stufe 2: Reinforcement Learning per Self-Play

- Verfahren: PPO mit Self-Play, z. B. Godot RL Agents (`godot_rl_agents` + `stable-baselines3`).
- Godot läuft headless als Umgebung. So gibt es die Regeln nur einmal (`scripts/core`) und nicht
  zusätzlich in Python.
- Belohnungen:

  | Ereignis | Belohnung |
  |---|---|
  | Sieg | +1,0 |
  | 2. Platz | +0,3 |
  | Niederlage | 0 |
  | Siegpunkt gewonnen | +0,05 |
  | Siegpunkt verloren (z. B. Bonus weg) | −0,05 |
  | Ungültige Aktion | −0,01 |
  | Abwurf bei 7, je Karte | −0,02 |

- Alle Hilfsbelohnungen (alles außer der Platzierung) werden im Lauf des Trainings linear auf 0
  heruntergefahren. Es gibt keine volksspezifischen Belohnungen.
- Liga-Training: Gespielt wird auch gegen ältere Versionen, damit der Bot nicht nur gegen sich selbst gut ist.
- Die trainierten Bots könnten später Computergegner werden. Sie werden jetzt nicht eingebaut, aber so
  gebaut, dass das möglich bleibt.

## Stufe 3: Werte-Optimierer für die Völker

- Ein Optimierer (z. B. CMA-ES) sucht Werte für `data/balance.json` → `peoples`.
- Grenzen: kleine und mittlere Änderungen. Erlaubt sind ±1 je Wert und neue kleine Stärken oder
  Schwächen nach Art von „Großer Laderaum“. Fähigkeiten werden nicht abgeschafft.
- Zielfunktion (Gewichtung in Klammern):
  - Abweichung der Siegquoten von 25 % (hoch)
  - Vorteil durch die Sitzreihenfolge (mittel)
  - Spieldauer 50–80 Züge auf dem Normalbrett (mittel)
  - Spannung: Führungswechsel und Aufholjagden (mittel)
  - Größe der Änderung (mittel)
  - Jede Fähigkeit wird regelmäßig genutzt (niedrig)

## Absicherung

- Ausgewertet wird auf zurückgehaltenen Seeds, die im Training nie vorkamen.
- Gegenprobe mit dem einfachen Standard-Bot.
- Das Ergebnis ist ein Vorschlag an Mattis. `balance.json` wird erst nach seiner Entscheidung geändert.

## Rechner

- Der PC hat 32 GB, davon sind oft nur 3–4 GB frei. Darum laufen höchstens 2 Godot-Prozesse bzw.
  2 Umgebungen gleichzeitig. Die Netze bleiben klein, es gibt regelmäßig Checkpoints, und jeder Lauf ist
  abbrechbar und fortsetzbar. Lieber langsam über mehrere Nächte.
- Python 3.12 nur für Stufe 2, in einem venv unter `tools/ml/.venv` (nicht im Repo), nur CPU.
