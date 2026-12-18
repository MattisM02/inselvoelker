# Inselvölker 2.0 – Spielkonzept (Fassung 2: zwei Ebenen)

18.12.2026 · nur Konzept, kein Code, keine Credits. Alle Zahlen sind Startwerte für die Simulation, nichts davon ist getestet.

Diese Fassung folgt Mattis' Wunsch vom 18.12. morgens: Die Zahlen auf den Feldern und der Würfel bleiben. Ein Dorf erschließt ein Feld nur; gebaut wird im Feld selbst, in das man hineinzoomt.

## Die Idee in fünf Sätzen

Auf der Inselkarte würfelt man wie heute, und Felder mit der gewürfelten Zahl liefern. Ein Dorf an einer Ecke liefert selbst nichts, es öffnet nur seine bis zu drei Felder. In jedem Feld liegt ein kleines Baufeld mit sieben Plätzen: Dort stehen Bauernhof, Sägemühle oder Stollen mit einem Weg zum Dorf, und nur sie liefern, wenn die Zahl fällt. Gebäude lassen sich ausbauen, und Werkstätten machen aus Rohstoffen Waren. Wer aus Waren und Bernstein zuerst sein Wahrzeichen vollendet, gewinnt.

![Inselkarte und Zoom in ein Feld](img/inselvoelker_2_0_zwei_ebenen.svg)

## Ebene 1: Inselkarte

- Eine Insel aus Sechseckfeldern mit Zahlen von 2 bis 12 ohne 7, wie heute. In der Mitte liegt statt der Wüste der Festplatz, daneben drei Bernsteinfelder.
- Dörfer stehen an Ecken, Wege an Kanten, mit der heutigen Abstandsregel. Ein Feld hat dadurch höchstens drei Dörfer.
- Ein Dorf liefert nichts. Es gibt Zugang zum Baufeld seiner Felder und einen reservierten Bauplatz in jedem davon.
- Städte gibt es nicht mehr. Wachstum kommt aus dem Ausbau im Feld.
- Start: 2 Dörfer und 2 Wege wie heute, dazu an jedem Startdorf 1 Produktionsgebäude gratis.

## Ebene 2: Feld-Ansicht

- Jedes Feld hat **7 Bauplätze**: einen vor jeder Ecke und einen in der Mitte.
- **Produktionsgebäude** passend zur Landschaft: Sägemühle (Wald, Holz), Lehmgrube (Hügel, Lehm), Bauernhof (Weide, Wolle), Mühle (Acker, Getreide), Stollen (Gebirge, Stein), Bernsteinhütte (Bernsteinfeld). Fällt die Zahl des Felds, liefert jedes Gebäude nach seiner Stufe.
- **Werkstätten** dürfen auf jedem Feld stehen und arbeiten in jedem eigenen Zug von selbst, ohne Würfel: Zimmerei (2 Holz → 1 Bretter), Ziegelei (2 Lehm → 1 Ziegel), Weberei (2 Wolle → 1 Tuch), Backhaus (2 Getreide → 1 Brot), Goldschmiede (1 Bernstein + 1 Tuch → 1 Schmuck).
- **Kurze Wege:** Steht die Werkstatt neben dem passenden Produktionsgebäude, liefert sie 1 Ware mehr.
- **Weg zum Dorf:** Man baut auf dem reservierten Platz vor dem eigenen Dorf oder neben einem eigenen Gebäude. Das Spiel zeichnet den Weg von selbst; er kostet nichts, zeigt aber, wem was gehört.
- Je Spieler höchstens 2 Produktionsgebäude je Feld. Sonst würde ein einziger Wurf zu viel entscheiden.

| Bau | Kosten | Wirkung |
| --- | --- | --- |
| Weg (Karte) | 1 Holz, 1 Lehm | verbindet Dörfer |
| Dorf | 2 Holz, 1 Lehm, 1 Getreide | öffnet bis zu 3 Felder |
| Produktionsgebäude | 1 Holz, 1 Lehm | Stufe 1: 1 Rohstoff, wenn die Zahl fällt |
| Ausbau auf Stufe 2 | 2 Ziegel, 1 Stein | 2 Rohstoffe |
| Ausbau auf Stufe 3 | 3 Ziegel, 2 Bretter | 3 Rohstoffe, dazu 1 bei der Nachbarzahl (siehe Würfelglück) |
| Werkstatt | 2 Holz, 1 Stein | 2 → 1 je eigenem Zug, ausgebaut 4 → 2 |
| Wahrzeichen Stufe 1 / 2 / 3 | 4 Bretter + 4 Ziegel / 4 Stein + 4 Brot + 2 Bernstein / 4 Schmuck | Stufe 3 gewinnt |

## Mehrere Völker an einem Feld

Meine Empfehlung: **ein geteiltes Baufeld mit je einem reservierten Platz.**

- Der Platz vor dem eigenen Dorf gehört nur diesem Volk. Niemand kann ganz verdrängt werden.
- Die übrigen Plätze (freie Ecken und die Mitte) bekommt, wer zuerst baut. Die Mitte grenzt an alle Plätze und ist deshalb für Werkstätten am wertvollsten.
- Liegen drei Dörfer am Feld, bleiben nach den drei reservierten Plätzen vier zum Wettlauf.
- Feste Hälften habe ich verworfen: Sie nehmen dem Feld jede Spannung und passen nicht zu einem, zwei oder drei Dörfern.

## Würfelglück ausgleichen

- **Werkstätten laufen ohne Würfel.** Der Würfel bringt Rohstoffe, die Verarbeitung läuft gleichmäßig.
- **Stufe 3 mit Nachbarzahl:** Ein Gebäude auf Stufe 3 liefert auch 1 Rohstoff, wenn die Zahl fällt, die um eins näher an der 7 liegt (bei einer 4 also auch bei 5). Wer investiert, hängt weniger am Glück.
- **Fleiß:** Wer bei einem Wurf leer ausgeht, bekommt 1 Fleiß. 3 Fleiß werden von selbst zu 1 Rohstoff aus einem eigenen Feld.
- **Streuung:** Ein Dorf öffnet drei Felder mit drei Zahlen.
- **Die 7:** Der Sturm wandert bis zu 2 Felder weiter und legt ein Feld still. Es gibt keinen Diebstahl und kein Abwerfen der halben Hand; stattdessen gilt eine Lagergrenze von 12.

## Ein Zug

1. **Würfeln.** Felder mit der Zahl liefern. Pasch: zusätzlich kommt der Fahrende Händler (zweimal 2:1 tauschen oder 1 Schriftrolle kaufen).
2. **Werkstätten** verarbeiten von selbst.
3. **Handeln und bauen:** höchstens 3 Bauaktionen, egal auf welcher Ebene.
4. **Volksfähigkeit**, höchstens 1 Schriftrolle, höchstens 1 Fähigkeit lernen.
5. **Zug beenden.**

## Am Sofa ohne viel Zoomen

- **Gebaut wird nur im eigenen Zug.** Die Kamera gehört dem aktiven Spieler.
- **Die Karte zeigt alles Wichtige:** Jedes Feld trägt kleine Marken je Volk (Gebäude und Stufe als Sterne). Wer wo wie stark ist, sieht man ohne Zoom.
- **Bauliste statt Suchen:** „Bauen“ in der Aktionsleiste zeigt alle möglichen Bauten über alle eigenen Felder mit Vorschau („Wolle +1 bei 8“). Nach der Wahl fährt die Kamera von selbst ins Feld, man wählt den Platz, und sie fährt zurück.
- **Direkt hinein:** A auf einem Feld neben einem eigenen Dorf öffnet es, B schließt. Die Fahrt dauert unter einer halben Sekunde.
- **Ernte auf der Karte:** Erträge fliegen wie heute vom Feld zur Spielertafel, ohne Zoom.

## Sieg, Bernstein, Händler, Skilltree

- **Sieg:** Wer im eigenen Zug die dritte Stufe seines Wahrzeichens auf dem Festplatz baut, gewinnt. Siegpunkte, Längster Handelsweg und Stärkste Wache entfallen.
- **Bernstein:** drei Felder am Festplatz mit eigenen Zahlen. Wer gewinnen will, muss ein Dorf dorthin bringen; das ist der Wettlauf zur Mitte.
- **Fahrender Händler bei Pasch** und **Schriftrollen** statt Entwicklungskarten bleiben wie in Fassung 1.
- **Skilltree je Volk** bleibt: Grundgabe, zwei Äste, Meisterschaft; Lehrgeld sind Brot und Tuch. Die Äste passen jetzt zu den Ebenen:

| Volk | Schwerpunkt | Beispiele |
| --- | --- | --- |
| Handelsliga | Tausch und Händler | Bank 3:1, Händler kommt auch bei 7, Werkstätten tauschen 1 Ware 1:1 |
| Bergvolk | hohe Stufen | Ausbau kostet 1 Ziegel weniger, Stollen auf Stufe 3 liefern 4 |
| Waldläufer | breit bauen | Sturmfeld liefert trotzdem, drittes Produktionsgebäude je Feld, Kurze Wege zählen doppelt |
| Seefahrerbund | Küste | Häfen schon mit Weg, Küstenfelder haben für sie einen achten Bauplatz, Kaperfahrt |

## Was ich aus Fassung 1 empfehle

| Baustein | Empfehlung |
| --- | --- |
| Wahrzeichen als Sieg | **Behalten.** Es ist der klarste Unterschied zu Catan und zeigt den Stand für alle. |
| Bernstein | **Behalten**, als Felder in der Mitte der einen Insel. |
| Produktionsketten, Stufen, Kurze Wege | **Behalten**, jetzt im Feld. Siehe [Anhang](inselvoelker_2_0_produktion.md). |
| Skilltree, Fahrender Händler, Schriftrollen | **Behalten.** |
| Startinseln, Hauptinsel, Schiffe, Nebel | **Vorerst streichen.** Zwei Ebenen plus Archipel sind zu viel auf einmal. Später als eigener Kartentyp möglich. |
| Seewege mit Laderaum | **Streichen.** Die Logistik steckt jetzt in den Wegen im Feld. |
| Gebäude liefern ohne Würfel | **Nur noch Werkstätten.** |

Fassung 1 (Archipel, keine Zahlen, Schiffe) bleibt als Variante im Verlauf: PR #154, Karte in [img/inselvoelker_2_0_karte.svg](img/inselvoelker_2_0_karte.svg).

## Computergegner und Partielänge

- **Bots:** Die Karte bleibt wie heute, also bleiben Dorf- und Wegewahl des heutigen Planers nutzbar. Neu ist die Wahl im Feld: Platz, Gebäude, Ausbau. Sie lässt sich nach „erwarteter Ertrag je Wurf pro Kosten“ bewerten. Das ist deutlich weniger neu als in Fassung 1.
- **Länge:** Ich rechne mit 45–60 Minuten zu viert, weil zur heutigen Partie das Bauen im Feld dazukommt. Stellschrauben: 3 Bauaktionen je Zug, Startgebäude, Kosten des Wahrzeichens. Das ist eine Schätzung, keine Messung.

## Was vom heutigen Code bleibt

- **Bleibt:** Hexbrett mit Ecken und Kanten, Zahlen, Würfelbühne, Ertrags-Effekte, Dörfer und Wege mit Abstandsregel, Häfen, Sturm, Handel, Lobby, Menüs, Controller, Speichern (neues Format), Ton, Steam, große Teile der Bots und der Regeltests.
- **Fällt weg:** Städte, Entwicklungskarten in heutiger Form, Siegpunkte, Längster Handelsweg, Stärkste Wache, Abwerfen und Stehlen bei der 7.
- **Neu:** Baufeld je Feld (Daten, Kamera-Zoom, kleine Gebäude in 3 Stufen), Werkstätten und Waren, Bauliste, Feldmarken auf der Karte, Wahrzeichen, Skilltree, Händler, Anleitung.
- Geschätzt bleiben rund drei Viertel des Codes, deutlich mehr als in Fassung 1. Aufwand grob 2–3 Wochen im heutigen Tempo statt 3–4.

## Abgrenzung zu Catan

Ehrlich gesagt: Diese Fassung liegt wieder näher an Catan als Fassung 1. Zahlenfelder, Würfelertrag, Dörfer an Ecken und Wege an Kanten sind genau das, woran man Catan erkennt.

| Wie Catan | Eigen |
| --- | --- |
| Sechseckfelder mit Zahlen, 2 Würfel | Dorf liefert nichts; erst Gebäude im Feld liefern |
| Dörfer an Ecken, Wege an Kanten | zweite Ebene: Baufeld mit 7 Plätzen, Wettlauf um Plätze |
| fünf ähnliche Rohstoffe | Waren, Werkstätten, drei Ausbaustufen |
| Tauschhandel, Häfen | Wahrzeichen statt 10 Siegpunkten; keine Städte, keine Sonderkarten |
| | Sturm wandert, kein Diebstahl; Fleiß gegen Würfelpech |
| | vier Völker mit Skilltree, Fahrender Händler bei Pasch |

Wer mehr Abstand will: Wege auf der Karte streichen (neue Dörfer dann höchstens zwei Ecken vom eigenen Gebiet), eine andere Inselform, Getreide gegen Fisch tauschen. Das ist keine Rechtsberatung; vor dem Verkauf sollte ein Anwalt draufschauen.

## Risiken

- **Nähe zu Catan** bleibt das größte Risiko dieser Fassung.
- **Zwei Ebenen am Sofa:** Mitspieler sehen beim Zoom kurz nur ein Feld. Bauliste und Feldmarken müssen das auffangen.
- **Lesbarkeit:** kleine Gebäude und Stufen bei 1280 × 720.
- **Länge:** Bauen im Feld verlängert Züge.
- **Ein starkes Feld:** Wer früh eine 6 oder 8 besetzt und ausbaut, zieht davon. Die Grenze von 2 Produktionsgebäuden und der Sturm müssen reichen.

## Offene Fragen an Mattis

1. Ist die Nähe zu Catan in dieser Fassung in Ordnung, oder soll ich einen der Abstandshebel fest einbauen (zum Beispiel keine Wege auf der Karte)?
2. Geteiltes Baufeld mit reserviertem Platz, wie empfohlen?
3. Archipel und Schiffe wirklich streichen, oder als späteren Kartentyp vormerken?
4. Soll der Weg im Feld automatisch entstehen (Empfehlung), oder will man ihn selbst Stück für Stück bauen?
