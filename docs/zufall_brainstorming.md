# Zufall und Glück – Brainstorming (nicht gebaut)

18.12.2026 · nur Ideen, kein Code, keine Credits. Frage von Mattis: „Wie kann man das Spiel mit Zufall oder Glück noch reizvoller machen?“ Gilt für beide Modi: Klassisch ([SPEC.md](../SPEC.md)) und Archipel-Testmodus ([archipel_testmodus.md](archipel_testmodus.md), [inselvoelker_2_0.md](inselvoelker_2_0.md)).

## Prinzipien

1. **Glück erzeugt Entscheidungen, statt sie zu ersetzen.** Ein Zufall soll eine Frage stellen („Riskiere ich das?“, „Welche der drei Gaben?“), nicht nur Punkte verteilen.
2. **Sichtbar und feierbar am Sofa.** Jeder Zufall passiert groß in der Mitte des Bildschirms, mit Ton, und alle sehen ihn zugleich. Nichts Wichtiges wird heimlich gewürfelt.
3. **Gegen Frust abgefedert.** Pech darf weh tun, aber nicht lange. Wer leer ausgeht, bekommt etwas dafür; nichts nimmt einem Spieler den Großteil seines Besitzes.
4. **Angekündigt vor Überraschung.** Was viel ändert, kündigt sich eine Runde vorher an. Dann kann man sich darauf einstellen.
5. **Balance bleibt messbar.** Jede Regeländerung läuft durch die Simulation (Ziel 22–28 % Siegquote je Volk) und ist in `data/balance.json` bzw. `data/archipel.json` abschaltbar.

Schon vorhanden und weiter gültig: Sturm bei der 7 (Klassisch mit Diebstahl, Archipel ohne), Händler bei Pasch und Fleiß im Archipel, Werkstätten ohne Würfel, Fund beim Entdecken einer Insel.

Legende: **Aufwand** klein = ein bis zwei Tage, mittel = drei bis fünf Tage, groß = über eine Woche, jeweils mit Tests und Bot-Anpassung.

---

## A. Würfel-Momente

### 1. Glückstaler für Pechvögel
- **Was:** Wer bei einem Wurf (auch im fremden Zug) nichts bekommt, obwohl er Gebäude hat, erhält nach 3 leeren Würfen in Folge einen Glückstaler (höchstens 2). Einen Taler kann man im eigenen Zug einlösen: entweder **den eigenen Wurf einmal wiederholen**, bevor ausgezahlt wird, oder 1 Rohstoff nach Wahl nehmen.
- **Warum spannend:** Pech wird zur Ressource. Der Neuwurf ist ein Zock (der neue Wurf kann schlechter sein oder eine 7 werden) und ein großer Sofa-Moment: alle schauen auf die rollenden Würfel.
- **Modus:** beide. Im Archipel ersetzt oder ergänzt er Fleiß (Fleiß bleibt der sichere Weg, der Taler der riskante).
- **Risiko:** Neuwurf der 7 durch den aktiven Spieler ist sehr stark (Sturm nach Wunsch). Abfederung: Mit dem Neuwurf darf man eine 7 nicht absichtlich „wegwerfen“ oder erzwingen, er ist nur vor der Auszahlung und nur ohne 7 im ersten Wurf erlaubt.
- **Aufwand:** klein bis mittel (Zähler je Spieler, Knopf „Neu würfeln“ fest in der Würfelbühne, Bot-Regel „Neuwurf, wenn ich bei der aktuellen Zahl nichts bekomme“).

### 2. Pasch-Händler auch im Klassisch-Modus
- **Was:** Bei jedem Pasch legt der Fahrende Händler am Brettrand an, wie im Archipel. Im Klassisch-Modus: in diesem Zug einmal 2:1 mit der Bank tauschen.
- **Warum spannend:** Pasch ist bisher im Klassisch-Modus bedeutungslos. 1 zu 6 je Wurf ist häufig genug für ein Wiedersehen und selten genug für Jubel.
- **Modus:** Klassisch (Archipel hat ihn schon).
- **Risiko:** Hilft der Handelsliga besonders (sie tauscht ohnehin 3:1). Abfederung: Für die Handelsliga gibt der Händler statt des Kurses 1 Rohstoff gratis; Simulation prüfen.
- **Aufwand:** klein (Logik und Ansage aus `a_screen.gd` übernehmen, Schiffsfigur aus `a_models.gd`).

### 3. Heiße und kalte Zahlen
- **Was:** Neben jedem Zahlenchip zählt eine kleine Flamme bzw. Schneeflocke mit, wie lange die Zahl nicht gefallen ist (ab 6 Runden „kalt“). Fällt eine kalte Zahl endlich, gibt es einen eigenen Jubelton und alle Gebäude daran leuchten. Rein Anzeige, keine Regeländerung.
- **Warum spannend:** Würfelglück bekommt eine Geschichte („Die 4 ist seit acht Runden tot!“). Schadenfreude und Erlösung werden sichtbar, ohne die Wahrscheinlichkeit zu ändern.
- **Modus:** beide.
- **Risiko:** Verleitet zum Spielerirrtum („jetzt muss sie kommen“). Das ist am Sofa eher Spaß als Schaden. Lesbarkeit bei 1280 × 720 prüfen, Markierung klein halten und nie auf dem Chip selbst (Designkonzept: keine Bewegung auf Zahlenchips).
- **Aufwand:** klein.

---

## B. Ereignisse und Wetter

### 4. Ereignisse mit Ausrufer
- **Was:** Zu Beginn jeder dritten Runde zieht ein Ausrufer eine Ereigniskarte. Sie wirkt erst **in der folgenden Runde**, sodass jeder sich vorbereiten kann. Beispiele: Erntefest (Ackerland liefert doppelt), Holzfällerwoche (Wald +1 je Gebäude), Flaute (Archipel: Seewege halbe Ladung), Wanderzirkus (wer am wenigsten Rohstoffe hat, bekommt 2), Goldader (das Gebirge mit der seltensten Zahl liefert diese Runde bei jedem Wurf 1).
- **Warum spannend:** Eine Runde Vorlauf macht aus Glück Planung: Lohnt es sich jetzt noch, am Acker zu bauen? Verkaufe ich meine Wolle vor der Flaute?
- **Modus:** beide, mit getrennten Stapeln.
- **Risiko:** Mehr Text und längere Partien. Abfederung: höchstens 12 Karten je Stapel, jede in einem Satz; nur positive oder für alle gleiche Ereignisse, keine, die einen einzelnen Spieler bestrafen.
- **Aufwand:** mittel (Kartendaten in JSON, Ansage-Tafel, Bots kennen die Wirkung über eine einfache Bewertung).

### 5. Wetter auf See
- **Was:** Im Archipel zeigt eine Wetterfahne das Wetter der nächsten Runde: Rückenwind (Reichweite +2, Laderaum +2), Nebelbank (an einer Stelle kehrt Nebel zurück), Sturmflut (ein Seeweg fällt aus, wie der Sturm). Das Wetter wechselt zufällig, aber mit Vorhersage.
- **Warum spannend:** Die See fühlt sich lebendig an. Rückenwind öffnet für eine Runde eine weite Überfahrt, die sonst nicht ginge: ein Fenster, das man nutzen oder verpassen kann.
- **Modus:** Archipel.
- **Risiko:** Dritte Unsicherheit neben Würfel und Sturm; zu viel auf einmal. Abfederung: nur drei Wetter, „ruhige See“ (nichts passiert) in der Hälfte der Runden.
- **Aufwand:** mittel (Wasser-Shader bekommt Wind und Wellen als Stufen, keine neuen Assets).

### 6. Jahreszeiten-Rad
- **Was:** Alle vier Runden dreht sich ein Rad am Brettrand weiter: Frühling, Sommer, Herbst, Winter. Jede Jahreszeit stärkt einen Rohstoff leicht (+1 Ertrag bei Städten bzw. Stufe-3-Gebäuden). Die Reihenfolge ist fest, nur das Startfeld wird ausgelost.
- **Warum spannend:** Gibt Rhythmus und schöne Bilder (Schnee auf den Bergen, Herbstlaub, alles in Pastell). Halb Zufall, halb Planung.
- **Modus:** beide.
- **Risiko:** Optisch viel Arbeit; spielerisch eher schwach. Eher als späteres Polish.
- **Aufwand:** groß (Farbwechsel aller Landschaften, Licht), spielerisch klein.

---

## C. Entdeckung und Schatzfunde

### 7. Fundbeutel beim Entdecken
- **Was:** Wer eine Insel im Nebel entdeckt, zieht statt des festen Rohstoffs eine Marke aus einem Fundbeutel: 1 Rohstoff (häufig), 2 Rohstoffe, eine Ware, ein Schiffswrack (1 Bretter + Teile für ein Schiff), eine Flaschenpost (deckt eine ferne Insel auf), ein Glückstaler (Idee 1). Leere Kisten gibt es nicht. Eine Truhe öffnet sich groß in der Mitte.
- **Warum spannend:** Jede Überfahrt ins Unbekannte wird ein kleines Geschenk-Auspacken. Am Sofa raten alle mit.
- **Modus:** Archipel.
- **Risiko:** Ein früher Doppelfund kann einen Vorsprung schaffen. Abfederung: Beutel ohne Zurücklegen, sodass sich gute Funde über die Partie verteilen; Inhalt des Beutels jederzeit einsehbar.
- **Aufwand:** klein bis mittel (Truhe als Low-Poly-Form aus Code).

### 8. Verdeckte Eilande
- **Was:** Eilande zeigen bis zur ersten Überfahrt nur ihre Silhouette. Zahl und Rohstoff liegen verdeckt. Wer zuerst übersetzt, deckt auf und darf als Einziger sofort dort bauen.
- **Warum spannend:** Eine echte Risikoentscheidung: sicher zur Hauptinsel oder ins Ungewisse, wo vielleicht eine 6 mit Stein wartet?
- **Modus:** Archipel.
- **Risiko:** Ein Eiland mit 2 oder 12 fühlt sich wie verlorene Zeit an. Abfederung: Eilande tragen nur Zahlen von 3 bis 11, und wer ein schwaches Eiland aufdeckt, bekommt einen Glückstaler.
- **Aufwand:** klein (Nebel-Logik gibt es schon).

### 9. Entdecker-Rand im Klassisch-Modus (Option)
- **Was:** Lobby-Option „Unbekannte Küste“: Die Zahlenchips der Randfelder liegen verdeckt, bis die erste Straße oder Siedlung angrenzt. Die Startaufstellung erfolgt nur im aufgedeckten Inneren.
- **Warum spannend:** Bringt Entdeckerlust ins klassische Brett und belohnt frühes Ausbreiten (Waldläufer).
- **Modus:** Klassisch.
- **Risiko:** Verändert die Startwahl stark; Bots müssen mit Erwartungswerten planen. Nur als Option, Standard aus.
- **Aufwand:** mittel.

---

## D. Risiko, Wetten und Push-your-luck

### 10. Wette am Wurf
- **Was:** Während die großen Würfel wackeln (bevor der aktive Spieler wirft), dürfen **alle anderen** gleichzeitig mit ihrem eigenen Controller 1 Rohstoff setzen: „niedrig (2–6)“, „hoch (8–12)“ oder „Sturm (7)“. Treffer bekommen ihren Einsatz plus 1 zurück (bei Sturm plus 3), der Rest geht in die Bank. Zeitfenster 4 Sekunden, Setzen ist freiwillig.
- **Warum spannend:** Jeder Wurf betrifft alle, auch im fremden Zug. Lautes Mitfiebern und Schadenfreude, ohne den aktiven Spieler aufzuhalten.
- **Modus:** beide.
- **Risiko:** Im Mittel verliert man leicht (niedrig und hoch treffen je mit 15/36, die 7 mit 6/36), also lässt sich die Wette nicht ausnutzen; sie bleibt ein Spaß-Zock. Kann bei Gelegenheitsspielern Hektik erzeugen. Abfederung: abschaltbar in der Lobby, höchstens 1 Rohstoff je Wurf, Computer wetten selten.
- **Aufwand:** mittel (gleichzeitige Eingabe aller Controller, eine kleine feste Wett-Leiste über den Spielertafeln).

### 11. Schatzfahrt (Push-your-luck)
- **Was:** Ein Schiff, das nicht auf einem Seeweg fährt, kann auf Schatzfahrt gehen. Der Spieler deckt Marken aus dem Meeresbeutel nacheinander auf (Rohstoffe, Waren, Perlen = 1 Ware nach Wahl) und darf jederzeit heimkehren. Zieht er die zweite Welle, kentert die Fahrt: Die Beute ist weg, das Schiff bleibt erhalten und muss eine Runde aussetzen.
- **Warum spannend:** Der klassische „Noch eine?“-Moment. Alle rufen „Hör auf!“ oder „Weiter!“.
- **Modus:** Archipel (Klassisch hat keine Schiffe; dort siehe Idee 12).
- **Risiko:** Kann eine Partie in die Länge ziehen und zu Zock-Strategien führen. Abfederung: höchstens einmal je Zug und Schiff, zählt als Bauaktion; Beute höchstens 5 Marken; die erste Welle ist nur eine Warnung.
- **Aufwand:** mittel.

### 12. Geheimer Stollen (Push-your-luck für Klassisch)
- **Was:** Neue Entwicklungskarte „Stollen“: Ausgespielt deckt man Gesteinsmarken auf (Erz, Lehm, doppelt Erz) und darf jederzeit aufhören. Beim zweiten Einsturz ist alles verloren.
- **Warum spannend:** Bringt Push-your-luck ohne neue Brett-Elemente; passt zum Bergvolk.
- **Modus:** Klassisch.
- **Risiko:** Ändert den Kartenstapel und damit die Balance (Stärkste Wache, Fund). Simulation nötig.
- **Aufwand:** mittel.

### 13. Verdeckte Kiste beim Händler
- **Was:** Der Fahrende Händler (Idee 2 bzw. Archipel) bietet zusätzlich eine verschlossene Kiste für 2 beliebige Rohstoffe an. Inhalt: 1 bis 5 Rohstoffe, im Mittel etwa 3.
- **Warum spannend:** Eine kleine, freiwillige Wette, die man jederzeit ignorieren kann. Öffnen ist ein Feiermoment.
- **Modus:** beide.
- **Risiko:** gering, da freiwillig und im Mittel fair.
- **Aufwand:** klein.

---

## E. Belohnungs-Ziehungen

### 14. Drei Gaben, eine Wahl
- **Was:** Bei Meilensteinen (Klassisch: erste Stadt, Längster Handelsweg erstmals; Archipel: jede Monumentstufe, erster Seeweg) werden 3 Gaben aus einem Stapel aufgedeckt, der Spieler wählt eine. Beispiele: 2 Rohstoffe nach Wahl, 1 Straße gratis, ein Glückstaler, Sturm einmal versetzen, eine Runde Hafenkurs 2:1.
- **Warum spannend:** Zufall bestimmt das Angebot, der Spieler entscheidet. Fühlt sich wie Belohnung an und hat trotzdem eine Wahl.
- **Modus:** beide.
- **Risiko:** Belohnt den Führenden zusätzlich. Abfederung: siehe Idee 15; Gaben bewusst klein halten.
- **Aufwand:** mittel.

---

## F. Comeback-Glück

### 15. Rückenwind für Hintenliegende
- **Was:** Eine sichtbare, feste Regel statt versteckter Gewichtung: Wer am weitesten zurückliegt (Siegpunkte bzw. Monumentstufe, bei Gleichstand alle Betroffenen), sieht bei jeder Ziehung (Ideen 7, 13, 14) eine Option mehr, und der Händler besucht ihn bei einem Pasch auch im fremden Zug. Ein kleines Segel-Symbol an der Spielertafel zeigt, wer Rückenwind hat.
- **Warum spannend:** Hält alle bis zum Schluss im Spiel, ohne dass der Führende bestraft wird. Wer vorne liegt, weiß genau, warum der andere mehr Glück hat.
- **Modus:** beide.
- **Risiko:** Absichtliches Zurückhalten, um Rückenwind zu bekommen. Abfederung: Vorteile sind klein; Bots und Simulation zeigen, ob Zurückhalten sich lohnt.
- **Aufwand:** klein (sobald es Ziehungen gibt).

### 16. Schicksalsstapel statt Würfel (Option)
- **Was:** Lobby-Option „Gerechte Würfel“: Statt echter Würfel wird aus einem Stapel aller 36 Würfelergebnisse ohne Zurücklegen gezogen; nach 30 Zügen wird neu gemischt. Die Würfel rollen weiterhin, zeigen aber das gezogene Ergebnis.
- **Warum spannend:** Für Spieler, die echtes Würfelpech hassen. Zahlen fallen näher an der Erwartung, Ereignisse bleiben trotzdem überraschend.
- **Modus:** beide.
- **Risiko:** Kenner zählen Karten. Das ist eine legitime Strategie und am Sofa selten. Standard aus.
- **Aufwand:** klein.

---

## G. Feiern und Erinnern

### 17. Glückspilz und Pechvogel der Partie
- **Was:** Auf der Siegtafel ein kurzer Abschnitt: Welche Zahl fiel am häufigsten, wer bekam mehr als erwartet (Glückspilz), wer weniger (Pechvogel), der größte Einzelertrag, die längste Durststrecke. Dazu passende Steam-Erfolge („Siebenmal die 7“, „Gewonnen als Pechvogel“).
- **Warum spannend:** Glück wird nach der Partie zur Geschichte, über die man lacht. Wer verliert, hat eine Erklärung und einen Grund für Revanche.
- **Modus:** beide.
- **Risiko:** keines in der Regel, nur Platz auf der Siegtafel.
- **Aufwand:** klein (Würfelstatistik je Spieler mitschreiben; die Erfolge-Seite gibt es schon).

---

## Top 5 – Empfehlung mit Reihenfolge

Die Reihenfolge geht von „klein und ohne Balance-Risiko“ zu „größer und mit Simulation“. Jede Stufe macht die nächste besser.

1. **Glückspilz und Pechvogel + heiße/kalte Zahlen (17, 3):** reine Anzeige, ändert keine Regel, macht vorhandenes Würfelglück sofort sichtbar und feierbar.
2. **Glückstaler für Pechvögel (1):** dreht Frust in eine Entscheidung (Neuwurf-Zock oder sicherer Rohstoff) und ist die wichtigste Abfederung für alle weiteren Glücksideen.
3. **Pasch-Händler im Klassisch-Modus mit verdeckter Kiste (2, 13):** übernimmt, was im Archipel schon läuft, und gibt dem Pasch in beiden Modi einen Jubelmoment.
4. **Fundbeutel und verdeckte Eilande (7, 8):** machen den Nebel im Archipel zum Herzstück: Jede Überfahrt wird zu Risiko und Geschenk.
5. **Ereignisse mit Ausrufer (4):** bringt Abwechslung in jede Partie, mit einer Runde Vorlauf, damit es Planung bleibt statt Willkür.

Danach die stärkste Sofa-Idee prüfen: **Wette am Wurf (10)**, weil sie alle in jeden Wurf einbindet. Sie braucht aber einen Spieltest mit vier Controllern, ob es hektisch wird.

## Was davon Assets braucht

Nichts davon braucht zwingend Higgsfield-Credits. Truhe, Händlerschiff, Wetterfahne, Glückstaler und Ausrufer lassen sich als Low-Poly-Formen aus Code bauen. Eigene Töne (Truhe öffnen, Taler, Ausrufer-Glocke) wären ein Kandidat für ein späteres Storyboard.
