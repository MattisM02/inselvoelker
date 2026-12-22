# Inselvölker 2.0 – Spielkonzept (Fassung 3: eigene Insel, Seewege, Monument)

18.12.2026 · nur Konzept, kein Code, keine Credits. Alle Zahlen sind Startwerte für die Simulation, nichts davon ist getestet.

Diese Fassung folgt Mattis' Wünschen vom 18.12.: Zahlen und Würfel bleiben, ein Dorf erschließt Felder, gebaut wird im Feld. Dazu startet jedes Volk auf seiner eigenen Insel, Seewege verbinden die Inseln, es gibt keinen Bernstein, und das Ziel ist das Monument des eigenen Volkes.

## Die Idee in fünf Sätzen

Jedes Volk beginnt auf seiner Heimatinsel aus fünf Zahlenfeldern. Gewürfelt wird wie heute, aber ein Dorf liefert nichts: Es öffnet seine Felder, und erst Gebäude im Feld liefern, wenn die Zahl fällt. Werkstätten machen aus Rohstoffen Waren. Weil jeder Heimatinsel ein Rohstoff fehlt und die besten Zahlen auf der Hauptinsel liegen, baut man Häfen und Seewege. Wer zuerst das Monument seines Volkes in drei Stufen vollendet, gewinnt.

![Archipel mit Seewegen und Monumenten](img/inselvoelker_2_0_archipel.svg)

## Karte

- **Heimatinsel:** 5 Felder mit Zahlen (3, 4, 5, 9, 10 – ordentlich, aber nicht die besten). Ein Rohstoff kommt doppelt vor, einer fehlt ganz:

| Volk | Stärke (doppelt) | Es fehlt |
| --- | --- | --- |
| Bergvolk | Stein | Getreide |
| Waldläufer | Holz | Wolle |
| Handelsliga | Getreide | Lehm |
| Seefahrerbund | Wolle | Stein |

- **Hauptinsel:** 6 Felder um den Marktplatz, alle fünf Rohstoffe, und nur hier die Zahlen 6 und 8.
- **Eilande:** einzelne Felder im Meer, ein kurzer Seeweg für einen fehlenden Rohstoff.
- Die Karte ist von Beginn an sichtbar. Nebel und Entdecken lasse ich weg; das wäre eine dritte Sache neben Feld-Ansicht und Seewegen.
- Fremde Heimatinseln sind tabu für Dörfer. Dort darf man nur einen Handelsposten bauen (siehe Interaktion).

## Warum man zur Hauptinsel muss

1. **Der fehlende Rohstoff.** Ohne ihn lässt sich kein Monument vollenden. Es gibt ihn auf der Hauptinsel, auf Eilanden oder im Handel.
2. **Die besten Zahlen.** 6 und 8 fallen am häufigsten und liegen nur dort.
3. **Der Marktplatz.** Wer ein Dorf am Marktplatz hat, tauscht mit der Bank 2:1, und der Fahrende Händler legt dort an.
4. **Platz.** Fünf Heimatfelder reichen nicht für alle Gebäude und Werkstätten.

Eine Regel erzwingt es nicht. Wer nur handelt oder auf Eilande ausweicht, kann es versuchen, ist aber langsamer.

## Auf dem Feld (wie Fassung 2)

- Dörfer stehen an Ecken, Wege an Kanten, mit der heutigen Abstandsregel. Ein Dorf liefert nichts; es öffnet seine bis zu drei Felder. Städte gibt es nicht.
- Jedes Feld hat **7 Bauplätze**. Der Platz vor dem eigenen Dorf ist reserviert, um die übrigen gibt es einen Wettlauf. Der Weg zum Dorf entsteht von selbst.
- **Produktionsgebäude** (Sägemühle, Lehmgrube, Bauernhof, Mühle, Stollen) liefern, wenn die Zahl fällt: Stufe 1, 2, 3 = 1, 2, 3 Rohstoffe. Je Spieler höchstens 2 je Feld.
- **Werkstätten** arbeiten in jedem eigenen Zug ohne Würfel: Zimmerei (2 Holz → 1 Bretter), Ziegelei (2 Lehm → 1 Ziegel), Weberei (2 Wolle → 1 Tuch), Backhaus (2 Getreide → 1 Brot), Steinmetz (2 Stein → 1 Quader). Neben dem passenden Produktionsgebäude 1 Ware mehr.
- **Gegen Würfelpech:** Werkstätten ohne Würfel; Stufe 3 liefert mehr (die Nachbarzahl bringt seit Mattis 22.12.2026 nichts mehr: Rohstoffe nur für Felder, deren Zahl fällt); wer leer ausgeht, sammelt Fleiß (3 Fleiß = 1 Rohstoff).

| Bau | Kosten |
| --- | --- |
| Weg | 1 Holz, 1 Lehm |
| Dorf | 2 Holz, 1 Lehm, 1 Getreide |
| Produktionsgebäude | 1 Holz, 1 Lehm |
| Ausbau auf Stufe 2 / 3 | 2 Ziegel + 1 Stein / 3 Ziegel + 2 Bretter |
| Werkstatt | 2 Holz, 1 Stein |
| Hafen (an einem eigenen Küstendorf) | 2 Holz, 1 Wolle, das erste Schiff ist dabei |
| Weiteres Schiff | 2 Bretter, 1 Tuch |

Start: 2 Dörfer und 2 Wege auf der Heimatinsel, an jedem Dorf 1 Produktionsgebäude gratis. Wem zum Bauen der fehlende Rohstoff fehlt, tauscht mit der Bank 4:1.

## Häfen und Seewege

- **Überfahrt:** Von einem Hafen setzt ein Schiff zu einer Küste in Reichweite über (4 Meerfelder) und gründet dort ein Dorf mit Hafen. Man zahlt nur das Dorf. Schiffe werden nicht Feld für Feld bewegt.
- **Seeweg:** Zwei eigene Häfen mit einem Schiff dazwischen bilden einen Seeweg. Das Schiff pendelt von selbst.
- **Laderaum:** Was auf anderen Inseln entsteht, kommt über den Seeweg ins Lager: 4 Güter je Zug und Schiff. Der Rest wartet im Hafen (höchstens 6). Ein zweites Schiff verdoppelt die Menge.
- **Sturm:** Bei einer 7 wandert er bis zu 2 Felder, auch über Meer. Auf einem Feld liefert dieses nichts, auf einem Seeweg fällt die Fahrt aus. Kein Diebstahl, kein Abwerfen; Lagergrenze 12.

Mehr braucht die Logistik nicht: Hafen bauen, Schiff zuweisen, Laderaum beachten. Das Spiel zeigt „Seeweg voll“ mit einer Sanduhr.

## Sieg: das Monument des Volkes

Jedes Volk baut sein eigenes Monument auf der Heimatinsel, in drei Stufen. Wer im eigenen Zug Stufe 3 baut, gewinnt sofort. Siegpunkte gibt es nicht. Die Anforderungen passen zur Rolle des Volkes und verlangen immer auch Waren aus dem fehlenden Rohstoff.

| Volk | Monument | Stufe 1 | Stufe 2 | Stufe 3 |
| --- | --- | --- | --- | --- |
| Bergvolk | **Bergfried:** Turm aus Quadern mit Fahne | 4 Ziegel, 2 Quader | 6 Quader, 3 Bretter; ein Gebäude auf Stufe 3 | 10 Quader, 4 Brot |
| Waldläufer | **Baumhalle:** Halle unter einem alten Baum | 6 Bretter | 6 Bretter, 4 Tuch; Gebäude auf 5 Feldern | 8 Bretter, 4 Brot, 2 Quader |
| Handelsliga | **Großes Kontor:** Markthalle mit Kran | 4 Bretter, 4 Ziegel | je 2 von vier Waren; Dorf am Marktplatz | je 3 von allen fünf Waren |
| Seefahrerbund | **Leuchtturm:** weiß-blau, mit Feuer | 4 Ziegel, 2 Bretter | 4 Tuch, 4 Bretter; Häfen auf 3 Inseln | 6 Quader, 4 Tuch; 2 Seewege |

Das Monument wächst sichtbar auf der Heimatinsel, und eine Leiste im HUD zeigt die Stufe aller Völker.

## Ein Zug

1. **Würfeln.** Felder mit der Zahl liefern. Bei Pasch kommt zusätzlich der Fahrende Händler (zweimal 2:1 tauschen oder 1 Schriftrolle kaufen).
2. **Von selbst:** Werkstätten verarbeiten, Schiffe liefern.
3. **Handeln und bauen:** höchstens 3 Bauaktionen (Karte, Feld oder Hafen).
4. **Volksfähigkeit**, höchstens 1 Schriftrolle, höchstens 1 Fähigkeit lernen.
5. **Zug beenden.**

Am Sofa wie in Fassung 2: gebaut wird nur im eigenen Zug, Marken auf der Karte zeigen Gebäude und Stufen ohne Zoom, und die Bauliste fährt die Kamera von selbst ins Feld und zurück.

## Interaktion trotz getrennter Inseln

- **Handel lohnt sich:** Was dem einen fehlt, hat der andere doppelt. Getauscht wird wie heute im Zug des aktiven Spielers.
- **Handelsposten:** Mit einem Schiff darf man an einer fremden Heimatinsel einen Handelsposten bauen (1 Holz, 1 Lehm). Fällt dort die Zahl eines Felds mit dem Stärke-Rohstoff, bekommt man 1 davon, der Gastgeber auch 1 zusätzlich. Beide gewinnen, also lässt man es zu.
- **Hauptinsel:** Dort treffen sich alle. Wettlauf um die Ecken am Marktplatz und um Bauplätze in den Feldern mit 6 und 8.
- **Sturm:** Wer die 7 würfelt, lenkt ihn auf ein starkes Feld oder einen vollen Seeweg des Führenden.
- **Völker:** Kaperfahrt des Seefahrerbunds trifft Seewege, die Handelsliga verdient an fremden Tauschgeschäften mit.
- **Wettlauf:** Jeder sieht die Monumente der anderen wachsen.

Die ersten Runden spielt jeder eher für sich. Das ist gewollt als ruhiger Einstieg, bleibt aber ein Risiko (siehe unten).

## Völker und Skilltree

Grundgabe, zwei Äste, Meisterschaft wie bisher; Lehrgeld sind Brot und Tuch.

| Volk | Schwerpunkt | Beispiele |
| --- | --- | --- |
| Handelsliga | Tausch | Bank 3:1, Handelsposten liefern 2, Händler kommt auch bei 7 |
| Bergvolk | hohe Stufen | Ausbau kostet 1 Ziegel weniger, Steinmetz liefert 1 Quader mehr |
| Waldläufer | breit bauen | Sturmfeld liefert trotzdem, drittes Produktionsgebäude je Feld |
| Seefahrerbund | Seewege | Start mit Hafen, Reichweite 6, Laderaum 6, Kaperfahrt |

## Computergegner, Länge, Code

- **Bots:** Dorf-, Wege- und Feldwahl wie in Fassung 2. Neu ist die Insel-Ebene: wann übersetzen, wohin, wie viele Schiffe. Das lässt sich nach „fehlender Rohstoff zuerst, dann beste Zahlen“ ordnen. Seewege laufen von selbst und brauchen keine Planung je Zug.
- **Länge:** Ich rechne mit 50–70 Minuten zu viert, also am oberen Rand oder über dem Ziel. Stellschrauben: Startgebäude, Monument-Kosten, 3 Bauaktionen, kürzere Überfahrt.
- **Code:** Es bleiben Hexfelder mit Ecken und Kanten, Zahlen, Würfelbühne, Ertrags-Effekte, Dörfer und Wege, Sturm, Handel, Lobby, Menüs, Controller, Ton, Steam. Umgebaut wird der Brettaufbau (mehrere Inseln, Meer dazwischen). Neu sind Feld-Ansicht, Werkstätten, Häfen und Seewege, Monumente, Skilltree, Händler, Anleitung. Geschätzt bleiben rund zwei Drittel; Aufwand grob 3–4 Wochen im heutigen Tempo.

## Abgrenzung zu Catan

Der Abstand ist deutlich größer als in Fassung 2.

| Wie Catan | Eigen |
| --- | --- |
| Sechseckfelder mit Zahlen, 2 Würfel | Jeder startet auf eigener Insel statt Wettlauf um Startplätze |
| Dörfer an Ecken, Wege an Kanten | Dorf liefert nichts; Feld-Ansicht mit 7 Bauplätzen |
| fünf ähnliche Rohstoffe, Tauschhandel | Waren, Werkstätten, Ausbaustufen |
| | Seewege als Transport mit Laderaum |
| | je Volk ein eigenes Monument mit eigenen Anforderungen statt 10 Siegpunkten |
| | keine Städte, keine Sonderkarten, kein Diebstahl bei der 7 |
| | Skilltree je Volk, Fahrender Händler, Handelsposten |

Zur Ehrlichkeit: Für Catan gibt es eine Erweiterung mit Schiffen und Inseln. Dort sind Schiffe Wegstücke an Kanten; hier sind sie Frachter mit Laderaum zwischen Häfen. Das ist keine Rechtsberatung; vor dem Verkauf sollte ein Anwalt draufschauen.

## Risiken

- **Jeder für sich:** Auf getrennten Inseln kann die Anfangsphase wie vier Einzelspiele wirken. Handelsposten und der fehlende Rohstoff müssen früh ziehen.
- **Drei Ebenen:** Archipel, Insel und Feld auf einem Bildschirm; Lesbarkeit bei 1280 × 720.
- **Länge** über 60 Minuten.
- **Ungleiche Monumente** sind schwerer auszubalancieren als ein gemeinsames Ziel. Dafür gibt es die Simulation (Ziel 22–28 % je Volk).
- **Fehlender Rohstoff:** Wer ihn zu spät bekommt, hängt fest. Bank 4:1 und Eilande sind das Netz.

## Frühere Fassungen

- **Fassung 1 (PR #154):** Archipel ohne Zahlen; Gebäude liefern jede Runde, Würfel nur für Ereignisse, Nebel, Bernstein, ein gemeinsamer Festplatz. Karte: [img/inselvoelker_2_0_karte.svg](img/inselvoelker_2_0_karte.svg).
- **Fassung 2 (PR #156):** eine Insel mit Zahlen, Feld-Ansicht, Bernsteinfelder in der Mitte, Wahrzeichen auf dem Festplatz. Bild: [img/inselvoelker_2_0_zwei_ebenen.svg](img/inselvoelker_2_0_zwei_ebenen.svg). Die Feld-Ansicht dort gilt weiter.
- **Anhang:** [inselvoelker_2_0_produktion.md](inselvoelker_2_0_produktion.md) zu Ketten, Stufen, Meilensteinen und Prestige. Schmuck und Bernstein entfallen, Quader kommt dazu; bei Kosten gilt dieses Dokument.

## Offene Fragen an Mattis

1. Sind 50–70 Minuten in Ordnung, oder soll ich auf 45 kürzen (kleinere Monumente, mehr Startgebäude)?
2. Handelsposten auf fremden Heimatinseln: ja (Empfehlung, sonst zu wenig Berührung), oder bleibt die Heimat ganz unberührt?
3. Monument auf der Heimatinsel (Empfehlung, „Monument des Volkes“) oder alle vier nebeneinander auf der Hauptinsel?
4. Karte von Beginn an sichtbar (Empfehlung) oder doch Nebel zum Entdecken?
