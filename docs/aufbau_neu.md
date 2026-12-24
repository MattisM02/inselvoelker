# Aufbau NEU: ein Dorf in Bodenperspektive (Konzept und Stand)

Mattis, 24.12.2026: „Nicht die originale Map, sondern ein komplett neues Spiel. Man ist am Boden, sieht kein Wasser
und muss mit den Siedler-Rohstoffen ein Dorf bauen.“ Der bisherige Aufbau lief auf dem Sechseckbrett der Insel
(`docs/aufbau.md`) und wird durch dieses Konzept ersetzt. Arbeitsname im Code: **Dorf** (`scripts/dorf/`), im Menü
weiter „Aufbau (Vorschau)“, nur mit `--dev`. Klassisch und Archipel bleiben unberührt.

## Leitidee

Eine Lichtung im Wald. Kein Meer, keine Inselkarte, kein Feldraster. Ein Dorfplatz, ein paar Insulaner, ringsum
Bäume, Fels, Lehm und Wildkorn. Aus den fünf Rohstoffen von Inselvölker (Holz, Lehm, Wolle, Getreide, Erz) wächst
ein Dorf, das man frei auf das Gelände setzt.

Eigenständig, kein Nachbau: keine Namen, Figuren, Gebäude, Karten oder Bedienmuster anderer Spiele. Die Verbindung
zum Original ist Inselvölker selbst: dieselben Rohstoffe und Münzen, dieselben vier Völker mit Farbe und Form,
derselbe Low-Poly-Stil im warmen Licht, dieselbe Kartentisch-Oberfläche.

Eigener Kern der Bedienung: **zeigen statt einzeln führen.** Man wählt keine einzelnen Figuren aus und zieht keine
Auswahlrahmen. Man zeigt auf einen Baum und drückt „Schicken“ – das Dorf schickt den nächsten freien Insulaner.
Das geht mit Maus, Controller, Tastatur und Finger gleich gut und passt zur Regel „ein Joy-Con muss reichen“.

## Kamera

- Blick schräg über das Land, nah am Boden: Neigung 14° bis 62° (nie die Draufsicht des Bretts), Abstand 9 bis 62,
  Start 36° und 30. Frei schwenken, drehen, zoomen. Der Blickpunkt bleibt in der Lichtung.
- Der Horizont ist Wald: Die Lichtung ist von bewaldeten Höhen umschlossen, die im warmen Dunst verschwinden. Dort
  endet die Welt, ohne Wand und ohne Wasser.

## Gelände

- Rund, Durchmesser 96 Einheiten (ein Insulaner ist etwa 1,6 hoch), dahinter 42 Einheiten Kulisse aus Höhen und
  Tannen. Sanfte Wellen, flach um jeden Dorfplatz. Jeder Punkt liegt über null (Test `_test_world`).
- Erzeugt aus einem Startwert: gleiche Zahl, gleiche Welt. Werte in `data/dorf.json`.
- Jeder Dorfplatz hat Bäume, Fels, Lehmgrube und Wildkorn in Reichweite.
- Später: größere Karten für mehrere Dörfer, Bach und Furt als Hindernis sind möglich, aber keine Küste.

## Rohstoffe und Ketten

| Rohstoff | Quelle in der Landschaft | Dauerhafte Quelle (gebaut) | Wofür |
| --- | --- | --- | --- |
| Holz | Baum (10 Holz, dann Stumpf) | später Forsthaus (pflanzt nach) | jedes Gebäude |
| Lehm | Lehmgrube (50) | – | Hütte, später Ziegelbau |
| Getreide | Wildkorn (14) | Acker (ohne Ende, langsamer) | Insulaner |
| Wolle | – | Pferch mit Schafen (ohne Ende) | Insulaner |
| Erz | Fels (60) | später Stollen | Werkzeug, Wahrzeichen (Stufe 3) |

Die Kette ist sichtbar: Der Insulaner geht zur Quelle, arbeitet, trägt bis zu 4 Stück über dem Kopf zum nächsten
Lager und geht zurück. Ist die Quelle leer, nimmt er von selbst die nächste gleiche in der Nähe; gibt es keine,
liefert er ab und ist frei. Wilde Quellen sind schnell und endlich, gebaute langsam und dauerhaft – das zieht das
Dorf vom Sammeln zum Wirtschaften.

## Gebäude (Stand der Vorschau)

| Gebäude | Kosten | Wirkung |
| --- | --- | --- |
| Dorfplatz (Start) | – | Lager, 5 Schlafplätze, hier kommen neue Insulaner an |
| Hütte | 4 Holz, 2 Lehm | 3 Schlafplätze |
| Lager | 5 Holz | zweite Ablage: kürzere Wege |
| Acker | 3 Holz | Getreide ohne Ende, 2 Arbeitsplätze |
| Pferch | 4 Holz | Wolle ohne Ende, 2 Arbeitsplätze |
| Insulaner | 1 Getreide, 1 Wolle | ein Dorfbewohner mehr, solange ein Schlafplatz frei ist |

Frei setzen, in Achtelschritten drehen. Nicht auf Gebäude, Bäume, Fels, Steilhang oder außerhalb der Lichtung.
Bezahlt wird sofort; es entsteht eine Baustelle, die von unten nach oben wächst. Ein freier Insulaner baut von
selbst, weitere kann man schicken (bis 3). Wer Acker oder Pferch baut, bewirtschaftet ihn danach gleich.

Geplant (Stufen 2 bis 4): Forsthaus, Ziegelei, Werkstatt (Werkzeug macht Arbeit schneller), Wege (schneller
laufen), Wachturm, Markt (Handel), Wahrzeichen je Volk als Ziel.

## Steuerung

| | Maus | Tastatur | Controller | Finger (geplant) |
| --- | --- | --- | --- | --- |
| Zeigen | Zeiger | Fadenkreuz in der Bildmitte | Fadenkreuz in der Bildmitte | Tippen |
| Schicken | Linksklick aufs Ziel | Enter | A | Tippen, noch einmal tippen |
| Abrufen | Rechtsklick aufs Ziel | X | X | langes Tippen |
| Schwenken | Linksziehen | WASD / Pfeile | linker Stick | ein Finger ziehen |
| Drehen, Neigen | Rechts- oder Mittelziehen | Q / E (Achtel) | rechter Stick, LB / RB | zwei Finger drehen |
| Zoom | Rad | – | rechter Stick hoch / runter | zwei Finger |
| Bauleiste | Klick auf den Platz | Y, dann links / rechts, Enter | Y, dann links / rechts, A | Tippen |
| Setzen, Drehen, Abbrechen | Linksklick, Q / E, Rechtsklick | Enter, Q / E, Esc | A, LB / RB, B | Tippen, Knopf, Knopf |
| Pause | – | Tab, Esc | Start, B | Knopf |

Die Oberfläche: oben links Vorrat (fünf Münzen) und Insulaner (alle / Schlafplätze, daneben die Freien als hohle
Figur), unten mittig die Bauleiste mit festen Plätzen (Bild und Kosten, keine Worte), unten rechts die Tasten. Am
Ziel unter dem Zeiger ein kleines Schild: Rohstoff, Rest, Arbeitsplätze. Keine Erklärtexte im Spiel. Kein Knopf
bewegt sich (Test `dorf_screen_test`, „Plätze der Leiste unverändert“).

## Was unter der Haube bleibt

| Teil | Woher | Wie im Dorf |
| --- | --- | --- |
| Online (Code, Verschlüsselung, Lobby, Wiedereinstieg) | `scripts/net/*`, `net_aufbau.gd` | Der Host führt die Partie; Befehle und Zeitschritte gehen als Mitschrift an die Gäste. Der Regelkern ist dafür gebaut: fester Takt (10 Schritte je Sekunde), alles über `cmd()`, `why_not()` prüft jeden Wunsch, `to_dict()` / `from_dict()` liefert den ganzen Stand. Zufall gibt es nur beim Erzeugen der Welt. |
| Speichern, Fortsetzen | `b_save.gd` | derselbe Weg mit `DGame.to_dict()` |
| Computer in drei Stufen | `b_bot.gd` (Plan und Stufenwerte) | neuer Plan für das Dorf, Stufen wieder als Werte in der JSON-Datei |
| Handel unter Spielern | `b_game.gd` (Angebote), Tafeln in `b_hud.gd` | Regeln und Tafeln übernehmen, Markt als Gebäude dazu |
| Sofa: eigener Cursor je Mensch | `b_screen.hands` | siehe „Entscheidungen“: eine freie Kamera lässt sich nicht teilen |
| Münzflug, Schriftgröße im HUD | `b_hud.gd` (#436) | Rohstoff fliegt vom Lager in die Vorratstafel |
| Pause, Optionen, Tempo, Töne, Eingaben | gemeinsam | schon angeschlossen |

## Was vom alten Brett-Aufbau wegfällt

Sechseckbrett, Startplätze reihum, Tagestakt, Sturm und Wächter, Wege und Abstandsregel, Siegpunkte des Bretts,
Bauring an Ecken: `b_game.gd`, `b_bot.gd`, `b_screen.gd`, `b_hud.gd`, `b_people.gd`, `b_sites.gd`, ihre Tests und
Standbild-Werkzeuge. Sie bleiben im Repo, bis Online und Speichern im Dorf laufen (sie sind die Vorlage dafür),
und werden dann in einem eigenen PR gelöscht. Bis dahin ist der alte Aufbau nur noch über „Online hosten“ (mit
`--dev`) erreichbar; der Eintrag im Hauptmenü startet das Dorf.

## Stufen

1. **Vorschau (diese Nacht):** Welt, Kamera, Ernten und Tragen, fünf Bauten, Wachsen, Oberfläche, Tests. Ein Dorf,
   ein Mensch.
2. Ziel und Verlauf: Wahrzeichen als Sieg, Werkzeug, Wege, Forsthaus, Ziegelei; Speichern; Münzflug; wortlose
   Einführung in Bildern.
3. Mehrere Dörfer: Computer in drei Stufen, online über die bestehende Leitung, Handel.
4. Politur: Ton des Waldes, Tiere, Tageslicht, Film; der alte Brett-Aufbau wird gelöscht.

## Entscheidungen für Mattis

1. **Mehrere Menschen an einem Gerät.** Eine freie Kamera gehört einem Spieler. Möglich: geteilter Bildschirm
   (jeder sein Bild, kostet Leistung und Platz) oder Sofa nur gemeinsam an einem Dorf oder Sofa gar nicht (nur
   online). Empfehlung: geteilter Bildschirm zu zweit, sonst online.
2. **Ziel der Partie.** Wahrzeichen als Erster fertig bauen (wie im Archipel) oder Punkte wie klassisch oder
   freies Bauen ohne Ende. Empfehlung: Wahrzeichen, dazu ein freier Modus ohne Ziel.
3. **Miteinander oder gegeneinander.** Ohne Kampf (Wettlauf, Handel) wie bisher festgelegt oder später mit
   Wachturm und Überfällen. Empfehlung: ohne Kampf bleiben.
4. **Name** des Modus (Arbeitsname „Aufbau“).

## Dateien

| Teil | Datei |
| --- | --- |
| Werte | `data/dorf.json` |
| Regelkern ohne Anzeige | `scripts/dorf/d_game.gd` |
| Welt (Gelände, Wald, Gebäude, Insulaner, Kamera) | `scripts/dorf/d_world.gd` |
| Modelle aus dem Code | `scripts/dorf/d_mesh.gd` |
| Bildschirm (Eingaben, Uhr) | `scripts/dorf/d_screen.gd` |
| Oberfläche | `scripts/dorf/d_hud.gd` |
| Regeltests | `tests/dorf_tests.gd` |
| Test am Bildschirm | `tests/dorf_screen_test.tscn` |
| Standbilder | `tools/dorf_shots.tscn` |

Starten: `godot --path . -- --dev`, Hauptmenü **Aufbau (Vorschau)**.

Tests (CI-Reihe „aufbau“):

```
godot --headless --audio-driver Dummy --path . -s res://tests/dorf_tests.gd
godot --headless --audio-driver Dummy --path . res://tests/dorf_screen_test.tscn
```

Standbilder (mit Fenster): `godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_shots.tscn -- --out=<ordner>`
