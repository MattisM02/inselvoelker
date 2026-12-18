# Inselvölker 2.0 – Anhang: Skalieren und Produktionsketten

18.12.2026 · Antwort auf Mattis: „Ich möchte den Aspekt von Skalieren und systematischer Produktion noch mehr einbringen.“ Ergänzt [inselvoelker_2_0.md](inselvoelker_2_0.md). Nur Konzept; alle Zahlen sind ungetestete Startwerte.

**Stand nach Fassung 3 des Konzepts (eigene Insel, Seewege, Monument):** Produktionsketten, Gebäudestufen, Kurze Wege, Engpass-Anzeige, Meilensteine und Prestige gelten weiter, jetzt im Baufeld jedes Felds. Seewege mit Laderaum gelten in der einfachen Form des Hauptdokuments. Bernstein und Schmuck entfallen, dafür gibt es Quader aus Stein. Bei Kosten und Sieg gilt das Hauptdokument.

## Die Idee in vier Sätzen

Aus Rohstoffen werden in Werkstätten Waren, und erst aus Waren entstehen Schiffe, Ausbauten und das Wahrzeichen. Was einmal gebaut ist, läuft in jedem Zug von selbst. Jede Gebäudestufe verdoppelt die Menge, und Seewege bringen die Waren fremder Inseln mit begrenztem Laderaum nach Hause. Der Spieler baut und verbindet; das Rechnen übernimmt das Spiel.

![Beispiel-Produktionsbaum](img/inselvoelker_2_0_produktionsbaum.svg)

## Produktionsketten

| Ware | Werkstatt | Rezept je Zug | Wofür |
| --- | --- | --- | --- |
| Bretter | Zimmerei | 2 Holz → 1 | Schiffe, Ausbau, Wahrzeichen |
| Ziegel | Ziegelei | 2 Lehm → 1 | Ausbau, Wahrzeichen |
| Tuch | Weberei | 2 Wolle → 1 | Segel, Lehrgeld, Schmuck |
| Brot | Backhaus | 2 Getreide → 1 | Lehrgeld, Wahrzeichen |
| Schmuck | Goldschmiede (nur Herzinsel) | 1 Bernstein + 1 Tuch → 1 | letzte Stufe des Wahrzeichens |

- Stein bleibt ohne Werkstatt nutzbar. Mehl als eigene Zwischenstufe lasse ich weg: Drei Schritte je Kette sind für 30–60 Minuten zu viel.
- Eine Werkstatt kostet 2 Holz und 1 Stein und belegt einen Bauplatz auf einem beliebigen Feld. Sie verarbeitet in der Ernte von selbst, was da ist. Man kann sie anhalten, wenn man den Rohstoff lieber roh behält.
- **Kurze Wege:** Steht die Werkstatt neben dem passenden Rohstoffgebäude, liefert sie 1 Ware mehr. Das ist das Optimierungsrätsel auf dem Brett: Wo steht was?
- Dafür braucht es Platz: Die Heimatinsel wächst auf Dorf + 6 Felder. Wer skalieren will, muss trotzdem auf Eilande und die Herzinsel.

## Gebäudestufen

| Stufe | Menge je Zug | Kosten des Ausbaus |
| --- | --- | --- |
| 1 | 1 | Baukosten wie bisher |
| 2 | 2 | 2 Ziegel, 1 Stein |
| 3 | 4 | 3 Ziegel, 2 Bretter, 2 Stein |

Gilt für Rohstoffgebäude und Werkstätten (Werkstatt Stufe 2 verarbeitet 4 → 2). Die Stufe ist am Modell sichtbar: mehr Dach, zweiter Schornstein, Fahne.

## Logistik: Seewege als Förderbänder

- Was auf der Heimatinsel entsteht, liegt sofort im Lager. Was auf einer anderen Insel entsteht, muss über einen **Seeweg** nach Hause.
- Ein Seeweg verbindet zwei eigene Häfen. Man weist ihm ein Schiff zu; ab dann pendelt es von selbst und bringt je Zug so viele Waren, wie sein **Laderaum** fasst (Start 4; Ausbau auf 8 für 2 Bretter + 1 Tuch). Ein zweites Schiff auf demselben Weg verdoppelt die Menge.
- Was nicht mitkommt, bleibt im Hafen liegen (höchstens 6) und wartet auf den nächsten Zug.
- Steht der Sturm auf dem Seeweg, fällt die Fahrt in diesem Zug aus. So bleibt der Sturm wichtig, ohne etwas zu zerstören.
- Ein Schiff ist entweder Entdecker (von Hand gesteuert) oder Frachter (automatisch). Diese Wahl ist die eigentliche Logistik-Entscheidung.

## Engpässe ohne Rechenarbeit

- **Produktionstafel** (eine Taste): je Ware eine Zeile mit „+4 je Zug“ und dem Bestand. Das Spiel rechnet, der Spieler liest ab.
- **Engpass-Marke:** Das Spiel markiert das schwächste Glied jeder Kette mit einer Sanduhr, auf dem Brett und in der Tafel: „Zimmerei wartet auf Holz“, „Seeweg voll: 6 warten, 4 passen“.
- **Vorschau beim Bauen:** Vor dem Bestätigen zeigt der Bauplatz, was sich ändert („Bretter +2 je Zug“).
- **Höchstens 3 Bauaktionen je Zug.** Die Erträge wachsen, die Zahl der Entscheidungen nicht. So bleiben späte Züge so kurz wie frühe.

## Wachsende Erträge (Incremental-Gefühl)

- **Zielkurve:** etwa 2–3 Rohstoffe je Zug zu Beginn, 8–12 in der Mitte, über 20 am Ende. Die Kosten wachsen mit, das Wahrzeichen am stärksten. Jede Runde fühlt sich größer an als die davor.
- **Meilensteine:** offene Ziele für alle, etwa „5 Bretter in einem Zug“, „3 Inseln verbunden“, „erstes Gebäude auf Stufe 3“. Wer eines erreicht, bekommt eine Schriftrolle oder 1 freien Ausbau. Der Erste bekommt etwas mehr, die anderen gehen nicht leer aus.
- **Automatisierung zum Freischalten:**
  - Dauerhandel: Ein Hafen tauscht jeden Zug von selbst 3 einer Sorte gegen 1 einer anderen.
  - Verwalter: Ein Gebäude baut sich selbst aus, sobald die Waren da sind.
  - Lotse: Ein Frachter weicht dem Sturm aus.
- **Ernte als Schauspiel:** Die Ernte läuft als kurze Kette über das Brett (Karren, Schiffe, Zahlen steigen). Das Wachstum soll man sehen, nicht nachlesen.

## Zwischen den Partien (Prestige)

Meine Empfehlung: im Wettlauf keine Stärke-Boni aus früheren Partien. Am Sofa sitzen Neulinge neben Vielspielern, und Bots lassen sich sonst nicht ausbalancieren.

- **Chronik je Volk:** Partien und Meilensteine schalten Aussehen frei (Wahrzeichen-Varianten, Fahnen, Schiffsbemalung) und neue Auswahl (Kartenformen, zusätzliche Schriftrollen, alternative Startinseln für alle). Mehr Auswahl, nicht mehr Kraft.
- **Eigener Modus „Endlose Insel“** (allein oder gemeinsam, ohne Gegner): weiterbauen, so lange man will, mit immer größeren Aufträgen des Fahrenden Händlers. Dort gibt es echtes Prestige: Insel neu beginnen und einen dauerhaften Bonus mitnehmen. Hier passt das Incremental-Prinzip ganz, ohne den Wettlauf zu stören. Der Modus nutzt dieselben Regeln und Gebäude.

## Was sich am Grundkonzept ändert

| Grundkonzept | Mit Produktionsketten |
| --- | --- |
| Ausbau: 2 Stein, 1 Getreide, eine Stufe | drei Stufen, bezahlt mit Ziegeln, Stein und Brettern |
| Schiff: 1 Holz, 1 Wolle | 2 Bretter, 1 Tuch (das Startschiff des Hafens bleibt gratis) |
| Lehrgeld: Wolle + Getreide | Brot + Tuch |
| Wahrzeichen: 8 Bernstein + Grundrohstoffe | Stufe 1: 4 Bretter + 4 Ziegel · Stufe 2: 6 Stein + 4 Brot + 3 Bernstein · Stufe 3: 5 Schmuck |
| Ein Lager für alles, Grenze 9 | Lager 12 zu Hause, Hafenlager 6 je fremder Insel |
| Heimatinsel: Dorf + 4 Felder | Dorf + 6 Felder |
| Schiffe nur von Hand | Entdecker oder Frachter |

**Sieg:** bleibt der Wahrzeichen-Wettlauf. Neu ist, dass man nicht mehr Bernstein sammelt, sondern eine Kette bis zum Schmuck aufbauen muss, die bis zur Herzinsel reicht.

**Völker und Skilltree:** Die Äste bekommen klare Rollen: Ertrag, Kette, Logistik.

| Volk | Schwerpunkt | Beispiele |
| --- | --- | --- |
| Handelsliga | Logistik und Tausch | Dauerhandel 2:1, Frachter mit +2 Laderaum, Händler kauft Waren zum doppelten Wert |
| Bergvolk | hohe Stufen | Stufe 3 kostet 1 Ziegel weniger, Stollen auf Stufe 3 liefern 5, Steinmetz macht aus Stein Quader für das Wahrzeichen |
| Waldläufer | kurze Wege | Nachbarbonus zählt doppelt und auch über ein Feld Abstand, Werkstätten im Wald kosten kein Holz |
| Seefahrerbund | Seewege | Laderaum 6, Frachter fahren durch den Sturm, drittes Schiff |

## Computergegner, Fairness, Länge

- **Bots:** Feste Erträge lassen sich genau ausrechnen. Der Planer bewertet jeden Bau nach „Mehrertrag je Zug pro Kosten“. Das ist eher leichter als heute. Gefahr: Schwer optimiert besser als jeder Mensch; Leicht und Mittel bauen deshalb absichtlich ungünstiger.
- **Fair am Sofa:** Alle sehen dieselben Tafeln, alles ist offen, niemand muss rechnen.
- **Davonziehen:** Wachstum mit Zinseszins belohnt den Führenden. Dagegen stehen Meilensteine auch für Nachzügler, teure dritte Stufen, der Sturm auf Seewegen und ein kurzes Ende: Wer die Kette zum Schmuck hat, gewinnt binnen weniger Runden.
- **Länge:** Es gibt mehr zu bauen. Ich rechne mit 45–70 Minuten, also über dem Ziel. Stellschrauben: Startgebäude mit Werkstatt, höhere Startmengen, kleinere Wahrzeichen-Kosten.

## Risiken

- **Zu viel auf einmal:** 2.0 ist schon ohne Ketten größer als heute. Ketten, Stufen und Seewege zusammen können Gelegenheitsspieler überfordern.
- **Wartezeit:** Wer plant, braucht länger. Die Grenze von 3 Bauaktionen muss das auffangen.
- **Lesbarkeit:** Mengen, Stufen, Engpässe und Seewege auf einem Bildschirm für vier Spieler bei 1280 × 720.
- **Ausrechenbar:** Eine beste Baureihenfolge je Volk wäre langweilig. Zufallskarte, Nebel und der Wettlauf um Bauplätze müssen das verhindern.
- **Mehr Arbeit:** etwa 1–2 Wochen zusätzlich (Regeln, Tafeln, 5 Werkstatt-Modelle in 3 Stufen, Frachter-Animation), der Endlos-Modus noch einmal etwa 1 Woche.

## Empfehlung: in drei Schritten prüfen

Phase 0 (Regelkern und Simulation) spielt drei Fassungen gegeneinander:

1. **A:** Grundkonzept ohne Ketten.
2. **B:** A + Ketten, Stufen und kurze Wege.
3. **C:** B + Seewege mit Laderaum.

Die Simulation misst Länge, Fairness und wie weit der Führende davonzieht. Dann entscheidet Mattis nach einer Probepartie. Meine Vermutung: B ist der beste Kern, C lohnt sich, wenn die Züge kurz bleiben.

## Offene Fragen an Mattis

1. Soll der Wettlauf selbst so tief werden (Fassung C), oder reicht B, und die volle Tiefe kommt in den Modus „Endlose Insel“?
2. Darf eine Partie dafür 45–70 Minuten dauern?
3. Prestige: nur Aussehen und Auswahl (Empfehlung), oder doch kleine Start-Boni?
