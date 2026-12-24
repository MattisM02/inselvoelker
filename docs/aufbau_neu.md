# Aufbau NEU: ein Dorf in Bodenperspektive (Konzept und Stand)

Mattis, 24.12.2026: „Nicht die originale Map, sondern ein komplett neues Spiel. Man ist am Boden, sieht kein Wasser
und muss mit den Siedler-Rohstoffen ein Dorf bauen.“ Der bisherige Aufbau lief auf dem Sechseckbrett der Insel
(`docs/aufbau.md`) und wird durch dieses Konzept ersetzt. Arbeitsname im Code: **Dorf** (`scripts/dorf/`), im Menü
weiter „Aufbau (Vorschau)“, nur mit `--dev`. Klassisch und Archipel bleiben unberührt.

## Leitidee

Ein Dorf im Binnenland. Kein Meer, keine Inselkarte, kein Feldraster. Ein Dorfplatz auf einer Wiese, ein paar
Insulaner, ringsum Wald und vier weitere Landschaften, die je einen Rohstoff geben. Aus den fünf Rohstoffen von
Inselvölker (Holz, Lehm, Wolle, Getreide, Erz) wächst ein Dorf, das man frei auf das Gelände setzt.

Eigenständig, kein Nachbau: keine Namen, Figuren, Gebäude, Karten oder Bedienmuster anderer Spiele. Die Verbindung
zum Original ist Inselvölker selbst: dieselben Rohstoffe und Münzen, dieselben vier Völker mit Farbe und Form,
dieselben Landschaften wie auf dem Brett (Wald, Hügel, Weide, Acker, Gebirge – hier als Wald, Lehmhügel, Heide,
Kornaue, Felsland), derselbe Low-Poly-Stil im warmen Licht, dieselbe Kartentisch-Oberfläche.

Eigener Kern der Bedienung: **zeigen statt einzeln führen.** Man wählt keine einzelnen Arbeiter aus und zieht keine
Auswahlrahmen. Man zeigt auf einen Baum und drückt „Schicken“ – das Dorf schickt den nächsten freien Insulaner.
Das geht mit Maus, Controller, Tastatur und Finger gleich gut und passt zur Regel „ein Joy-Con muss reichen“.

## Kamera

Mattis, 24.12.2026 nach den ersten Mockups: „Kamera höher“ – erhöhter, leicht schräger Blick über ein größeres
Stück Land, nicht nah am Boden.

- Neigung 38° bis 70° (nie flach am Boden, nie die senkrechte Draufsicht des Bretts), Abstand 22 bis 175
  (weit genug, um das ganze Land zu überblicken),
  Start 52° und 62: Man sieht das Dorf samt den angrenzenden Landschaften. Frei schwenken, drehen, zoomen.
- Der Blickpunkt bleibt im bespielbaren Land. Dahinter steigen bewaldete Höhen an und verschwinden im warmen
  Dunst. Dort endet die Welt, ohne Wand und ohne Wasser.

## Gelände und Landschaften

- **Weitläufig** (Mattis, 24.12.2026: „groß und weitläufig, reichlich freier Bauplatz, lieber zu viel Platz als zu
  wenig“): rund, Durchmesser 250 Einheiten, die Wiese am Dorfplatz hat 24 Einheiten Radius, dazu liegen sieben
  freie Wiesen (Radius 14 bis 20) als Bauland im Land. Der Test verlangt, dass mindestens ein Fünftel aller
  Stellen im Land Bauplatz ist.
- Ein Insulaner ist etwa 2 hoch. Hinter dem Land folgen 45 Einheiten Kulisse aus Höhen und Tannen. Jeder Punkt liegt über null (Test `_test_world`). Erzeugt aus einem Startwert: gleiche Zahl, gleiche
  Welt. Werte in `data/dorf.json`.
- Sechs Landschaften, an Boden, Bewuchs und Höhe zu erkennen (Mattis: „mehr Biome“):

| Landschaft | Boden und Bewuchs | Rohstoff | Quelle |
| --- | --- | --- | --- |
| Wiese | helles Grün, wenige Blumen, flach | – | Bauland um den Dorfplatz |
| Wald | dunkles Grün, Tannen und Laubbäume | Holz | Baum (10, dann Stumpf) |
| Felsland | grauer Stein, Geröll, erhöht und schroff | Erz | dunkler Fels mit Erzadern (30) |
| Lehmhügel | Ziegelrot, dürre Büsche, sanfte Kuppen | Lehm | Lehmgrube (30) |
| Kornaue | Weizengold, kurze Halme | Getreide | Wildkorn (14) |
| Heide | Grün mit malvenfarbenem Heidekraut | Wolle | wildes Schaf (10, danach geschoren) |

- Jede Quelle zeigt drei Stufen: voll, ab der Hälfte halb (der Baum liegt am Stumpf, der Fels ist angebrochen, das
  Korn halb gemäht, das Schaf halb geschoren), am Ende leer (Stumpf, Geröll, Grube, Stoppeln, geschoren).
- Jeder Dorfplatz hat alle vier Rohstoff-Landschaften in Laufweite rings um seine Wiese; weitere liegen tiefer im
  Wald. Wer dorthin will, baut ein Lager davor.
- Kein Wasser: Das Dorf liegt im Binnenland. Eine Landschaft mit Wasser käme nur nach Rückfrage.
- Geplant: Felsland mit Steinbruch und Stollen, Moor (Torf als Brennstoff), Obstwiese – alles Landarten.

## Rohstoffe und Ketten

| Rohstoff | Wild (schnell, endlich) | Gebaut (langsam, ohne Ende) | Wofür |
| --- | --- | --- | --- |
| Holz | Baum im Wald | später Forsthaus (pflanzt nach) | jedes Gebäude, Waffen |
| Lehm | Grube im Lehmhügel | später Ziegelei | Hütte, Steinbauten |
| Getreide | Wildkorn in der Kornaue | Acker | Insulaner |
| Wolle | Schaf auf der Heide | Pferch | Insulaner |
| Erz | Fels im Felsland | später Stollen | Werkzeug, Waffen, Wahrzeichen |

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
**Gebäude stehen bündig** (Mattis, 24.12.2026): Jedes Haus steht auf dem höchsten Punkt seines Platzes, ein
steinernes Fundament füllt bis zum tiefsten. Nichts schwebt, keine Ecke steckt im Hang; breite Quellen (Fels,
Lehmgrube) sitzen auf dem tiefsten Punkt ihres Platzes.
Bezahlt wird sofort; es entsteht eine Baustelle, die von unten nach oben wächst. Ein freier Insulaner baut von
selbst, weitere kann man schicken (bis 3). Wer Acker oder Pferch baut, bewirtschaftet ihn danach gleich.

Geplant (Stufen 2 bis 4): Forsthaus, Ziegelei, Werkstatt (Werkzeug macht Arbeit schneller), Wege (schneller
laufen), Wachturm, Markt (Handel), Wahrzeichen je Volk als Ziel.

## Leben in der Welt (Animationen)

Mattis: „vielfältige Animationen“ – Insulaner und Welt sollen leben, Low Poly, aber abwechslungsreich.

- Insulaner: je Arbeit eine eigene Bewegung mit Werkzeug (Axt am Baum, Hacke am Fels, Spaten in der Grube,
  Sichel im Korn, Schere am Schaf, Hammer am Bau), Gehen mit Wippen, Tragen mit Last über dem Kopf, Warten mit
  Umsehen, Strecken und Winken.
- Welt: Bäume wiegen sich, wackeln unter der Axt und fallen; Staub am Bau und beim Fällen; Rauch aus den
  Schornsteinen; Halme und Fahne im Wind; Schafe grasen und heben den Kopf; Vögel kreisen über dem Wald.
- Alles aus dem Code (Vertex-Shader, MultiMesh), nichts vorgerendert; „Bewegung reduzieren“ in den Optionen
  beruhigt es.

## Militär

Mattis: Kaserne, Waffen als eigene Kette, Soldaten, die man bewegt und einsetzt. Stand: Kette, Wächter und Banner
sind spielbar; Gegner und Kampf sind offen (siehe Entscheidungen).

- **Schmiede** (Holz 4, Lehm 3): Ein Insulaner, den man hinschickt, macht aus 1 Erz und 1 Holz eine Waffe. Fehlt
  etwas, wartet er und verbraucht nichts. Waffen sind ein eigener Vorrat (Tafel oben, Speerzeichen).
- **Kaserne** (Holz 6, Lehm 4, Erz 2): Der Platz „Wächter“ in der Leiste kostet 1 Waffe. Der nächste freie Insulaner
  geht hin, übt mit dem Speer und ist dann Wächter. Wächter zählen zum Dorf (Schlafplatz), sammeln und bauen nicht.
- **Wächter:** Speer, Schild in Volksfarbe, Helm; eigene Bewegungen (Wache stehen und sich umsehen, Marsch, Üben).
  Ohne Befehl stehen sie im Ring um die Kaserne.
- **Sammelbanner:** Platz „Banner“ in der Leiste, dann auf den Boden zeigen: Alle Wächter ziehen dorthin und stehen
  im Ring um das Banner. Kein Auswahlrahmen, keine Einzelbefehle – derselbe Gedanke wie beim Schicken.
- **Geplant:** Wachturm, Gegner, Kampf (nach Mattis' Entscheidung), mehrere Trupps mit je eigenem Banner.
- Befehle im Regelkern: `enlist []`, `rally [x, z]`; Arbeit an der Schmiede über `send ["b", id]`.

## Speichern

- Ein Spielstand je Gerät im eigenen Ordner (`saves/dorf/dorf.json`), getrennt von Klassisch, Archipel und dem
  alten Brett-Aufbau. Inhalt: der ganze Stand des Regelkerns, Plätze, Tempo, Blick der Kamera.
- Gespeichert wird in der Pause („Speichern“), beim Verlassen ins Hauptmenü, beim Beenden und alle zwei Minuten
  Spielzeit von selbst. Absturzsicher über `SafeFile` (Zwischendatei, Sicherung).
- „Aufbau (Vorschau)“ im Hauptmenü setzt das Dorf fort. „Neu starten“ in der Pause beginnt ein neues Dorf.
- Eine beschädigte Datei baut kein Dorf: Dann gilt die Sicherung, sonst beginnt ein neues.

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

1. **Vorschau (diese Nacht):** Welt mit Landschaften, hohe Kamera, Ernten und Tragen, fünf Bauten, Wachsen,
   Oberfläche, Animationen, Tests. Ein Dorf, ein Mensch.
2. Ziel und Verlauf: Wahrzeichen als Sieg, Werkzeug, Wege, Forsthaus, Ziegelei; Speichern; Münzflug; wortlose
   Einführung in Bildern.
3. Militär: Schmiede, Waffen, Kaserne, Wächter, Wachturm.
4. Mehrere Dörfer: Computer in drei Stufen, online über die bestehende Leitung, Handel.
5. Politur: Ton des Waldes, Tageslicht, Film; der alte Brett-Aufbau wird gelöscht.

## Entscheidungen für Mattis

1. **Mehrere Menschen an einem Gerät.** Eine freie Kamera gehört einem Spieler. Möglich: geteilter Bildschirm
   (jeder sein Bild, kostet Leistung und Platz) oder Sofa nur gemeinsam an einem Dorf oder Sofa gar nicht (nur
   online). Empfehlung: geteilter Bildschirm zu zweit, sonst online.
2. **Ziel der Partie.** Wahrzeichen als Erster fertig bauen (wie im Archipel) oder Punkte wie klassisch oder
   freies Bauen ohne Ende. Empfehlung: Wahrzeichen, dazu ein freier Modus ohne Ziel.
3. **Militär: gegen wen und wie.** Mattis will Kaserne, Waffen und Soldaten. Offen: Gegner (wilde Räuber aus dem
   Wald, die Dörfer der Mitspieler oder beides) und Kampf (Wachen wehren selbsttätig ab oder man führt Trupps in
   den Angriff). Empfehlung: zuerst Räuber aus dem Wald und selbsttätige Abwehr, Angriff auf Mitspieler später
   als eigene Entscheidung.
4. **Name** des Modus (Arbeitsname „Aufbau“).

## Dateien

| Teil | Datei |
| --- | --- |
| Werte | `data/dorf.json` |
| Regelkern ohne Anzeige | `scripts/dorf/d_game.gd` |
| Welt (Gelände, Wald, Gebäude, Insulaner, Kamera) | `scripts/dorf/d_world.gd` |
| Mitschnitt aller Funktionen (Drehbuch, Beschriftung, Schnitt) | `tools/dorf_film.gd`, `tools/dorf_film.json`, `tools/dorf_film.py` |
| Modelle aus dem Code (Figuren, Quellen, Banner) | `scripts/dorf/d_mesh.gd` |
| Gebäude (Bibliothek, Bauart je Volk) | `scripts/aufbau/inhalt/gebaeude/gebaeude.gd` |
| Quellen mit Abbau-Stufen, Bewuchs, Bodenfarben, Wind (Bibliothek) | `scripts/aufbau/inhalt/biome/` |
| Bildschirm (Eingaben, Uhr) | `scripts/dorf/d_screen.gd` |
| Oberfläche | `scripts/dorf/d_hud.gd` |
| Spielstand | `scripts/dorf/d_save.gd` |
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
