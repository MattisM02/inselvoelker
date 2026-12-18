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

### Umsetzung

Statt Godot RL Agents gibt es eine schlanke eigene Anbindung. Godot läuft headless als TCP-Server,
Python spricht mit ihm über JSON-Zeilen.

- `scripts/ai/rl_codec.gd`: übersetzt das Spiel für das Netz.
  - Feste Aktionsliste mit 335 Einträgen, z. B. würfeln, bauen je Ecke/Kante, Handel je Rohstoffpaar,
    Angebote, Abwurf, Sturm, Fähigkeit.
  - Eine Maske nur gültiger Aktionen.
  - Beobachtung aus 1390 Zahlen: alles Öffentliche plus die eigene Hand, relativ zum eigenen Sitz.
    Der Codec ist unabhängig vom Training und könnte später einen Computergegner im Spiel steuern.
- `tests/rl_env_server.gd`: die Umgebung.
  - Befehle `spec`, `reset`, `step`, `quit`.
  - Heuristik-Sitze spielen intern mit den Gewichten aus Stufe 1.
  - Nach 300 Zügen wird eine Partie abgebrochen.
- `tools/ml/inselenv.py`: Gymnasium-Umgebung mit Aktionsmaske, Belohnungen wie oben und Liga-Gegnern.
  Ein Gegner ist ein Heuristik-Bot oder ein älteres Netz.
- `tools/ml/train.py`: MaskablePPO (`sb3_contrib`).
  - Netz 256×256, 2048 Schritte je Update. Bei einem Abbruch nach 300 Zügen bekommt PPO den echten letzten Zustand für die Restwert-Schätzung.
  - Liga mit 30 % Heuristik-Bots und bis zu 12 älteren Netzen, alle 50 000 Schritte ein Schnappschuss.
  - Die Hilfsbelohnungen sinken über 70 % des Trainings auf 0, nachgeführt vor jeder Sammelrunde.
  - Trainings-Seeds bleiben unter 900 000 000; ab dort sind die Partien für die Messung reserviert.
  - Fortsetzbar aus `tools/ml/runs/<lauf>/model.zip`.
- `tools/ml/evaluate.py`: misst auf zurückgehaltenen Seeds mit Wilson-Intervallen.
  - Gegen drei Heuristik-Bots.
  - Im Selbstspiel, wobei jedes Volk vom Netz gespielt wird.
- Vortraining durch Nachahmung, weil reines PPO das Bauen nicht entdeckt hat. Nach 1,85 Mio.
  Schritten gewann es 0 % gegen drei Heuristik-Bots und endete bei Ø 2,75 Siegpunkten.
  - `tests/bc_record.gd` (Logik in `tests/bc_recorder.gd`) zeichnet Partien des Heuristik-Bots als
    Codec-Aktionen auf: Beobachtung, Maske und Aktion je Entscheidung. Nur Abwürfe werden
    übersprungen, weil der Bot dort mehrere Karten auf einmal abwirft.
  - `tools/ml/pretrain.py` trainiert damit ein frisches Netz. Die Strategie lernt per
    Kreuzentropie, der Wert-Kopf lernt die abgezinste Platzierungsbelohnung.
  - Danach lernt `train.py` mit PPO und den freigegebenen Belohnungen weiter. Die Belohnungen
    ändern sich dadurch nicht.
- Einrichtung: Python 3.12, venv in `tools/ml/.venv`, nur CPU (`tools/ml/requirements.txt`). Das
  Training läuft speicherschonend mit 1 Umgebung und 1 Rechen-Thread.

### Ergebnis (Stand 16.12.)

Gemessen gegen drei Heuristik-Bots auf zurückgehaltenen Seeds:

| Netz | Siege | Ø Siegpunkte |
|---|---|---|
| nur PPO, 1,85 Mio. Schritte (liga1/liga2) | 0,0 % (0/200) | 2,75 |
| Nachahmung allein (500 Bot-Partien, trifft 71 % der Bot-Züge) | 2,0 % (6/300) | 5,5 |
| Nachahmung + PPO, 800 000 Schritte (80 % Bot-Gegner, Lernrate 1e-4) | 0,7 % (2/300) | – |

Mit dem Rechner, den wir haben, schlägt das Netz die Heuristik-Bots noch nicht. Fair wären 25 %.
Die Nachahmung hilft deutlich, aber PPO verbessert sie danach nicht. Das liegt an der dünnen
Belohnung bei rund 70 Zügen je Partie und an den wenigen Millionen Schritten, die auf der CPU
möglich sind.

Für Stufe 3 heißt das: Als Gegner und für die Balance-Messung bleiben die Heuristik-Bots mit den
Gewichten aus Stufe 1. Das RL-Netz ist kein Prüfstein für die Balance.

Mögliche nächste Schritte, nicht umgesetzt:
- deutlich mehr Rechenzeit, z. B. eine GPU oder viele Umgebungen parallel
- DAgger statt einfacher Nachahmung
- ein größeres Netz
- Belohnung in Bezug auf den Abstand zum Führenden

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

### Umsetzung

`tests/optimize_balance.gd` sucht per (1+λ)-Verfahren über 22 Volkswerte, je ±1 vom heutigen Stand
(Bankkurs, Abwurfgrenze, Stadtkosten, Abklingzeit und Stärke der Fähigkeit). Ein Kandidat wird nur
übernommen, wenn er auch auf frischen Partien besser ist. Der Lauf ist fortsetzbar (`--rounds=1` für
Abschnitte), `--focus=<volk>` legt den Schwerpunkt auf ein Volk, `--check=<n>` misst den besten Stand
auf Seeds nach, die die Suche nie benutzt. Ergebnis: `user://balance_opt/proposal.json`.
`balance.json` ändert der Optimierer nie; übernommen wird nur nach Mattis' Entscheidung.

### Ergebnis (16.12.2026)

Übernommen am 16.12.2026 (Entscheidung Mattis): Abklingzeit der Handelsliga-Fähigkeit 3 → 4 Züge, Bankkurs des
Bergvolks 5:1 → 6:1. Nachmessung auf 3500 frischen Partien mit trainierten Bots, Stand main nach
fairerem Brettgenerator (#59) und neuem Bot (#63):

| Volk | heute | nur Handelsliga | Vorschlag |
|---|---|---|---|
| Handelsliga | 28,8 % | 25,8 % | 27,5 % |
| Bergvolk | 28,7 % | 28,8 % | 25,6 % |
| Waldläufer | 20,9 % | 21,7 % | 22,7 % |
| Seefahrerbund | 21,7 % | 23,8 % | 24,3 % |

Mit dem Vorschlag liegen alle Völker in 22–28 %, Ø 67 Züge, Sitzvorteil 0,6 pp. Gegenprobe mit
einfachen (untrainierten) Bots: 24,5 / 24,9 / 21,3 / 29,2 %, dort wirkt der Seefahrerbund stärker.
Maßstab bleiben die trainierten Bots. Der Waldläufer ist in beiden Messungen das schwächste Volk.

## Absicherung

- Ausgewertet wird auf zurückgehaltenen Seeds, die im Training nie vorkamen.
- Gegenprobe mit dem einfachen Standard-Bot.
- Das Ergebnis ist ein Vorschlag an Mattis. `balance.json` wird erst nach seiner Entscheidung geändert.

## Rechner

- Der PC hat 32 GB, davon sind oft nur 3–4 GB frei. Darum laufen höchstens 2 Godot-Prozesse bzw.
  2 Umgebungen gleichzeitig. Die Netze bleiben klein, es gibt regelmäßig Checkpoints, und jeder Lauf ist
  abbrechbar und fortsetzbar. Lieber langsam über mehrere Nächte.
- Python 3.12 nur für Stufe 2, in einem venv unter `tools/ml/.venv` (nicht im Repo), nur CPU.
