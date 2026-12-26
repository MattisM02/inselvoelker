# Aufbau NEU: ein Dorf in Bodenperspektive (Konzept und Stand)

Mattis, 24.12.2026: „Nicht die originale Map, sondern ein komplett neues Spiel. Man ist am Boden, sieht kein Wasser
und muss mit den Siedler-Rohstoffen ein Dorf bauen.“ Der bisherige Aufbau lief auf dem Sechseckbrett der Insel
(`docs/aufbau.md`) und wird durch dieses Konzept ersetzt. Arbeitsname im Code: **Dorf** (`scripts/dorf/`), im Menü
weiter „Aufbau (Vorschau)“ (seit 25.12.2026 als dritte Modus-Karte hinter „Neues Spiel“, auch ohne `--dev`). Klassisch und Archipel bleiben unberührt.

## Leitidee

Ein Dorf im Binnenland. Kein Meer, keine Inselkarte, kein Feldraster. Ein Dorfplatz auf einer Wiese, ein paar
Insulaner, ringsum Wald und vier weitere Landschaften, die je einen Rohstoff geben. Aus den fünf Rohstoffen von
Inselvölker (Holz, Lehm, Wolle, Getreide, Erz) wächst ein Dorf, das man frei auf das Gelände setzt.

Eigenständig, kein Nachbau: keine Namen, Figuren, Gebäude, Karten oder Bedienmuster anderer Spiele. Die Verbindung
zum Original ist Inselvölker selbst: dieselben Rohstoffe und Münzen, dieselben vier Völker mit Farbe und Form,
dieselben Landschaften wie auf dem Brett (Wald, Hügel, Weide, Acker, Gebirge – hier als Wald, Lehmhügel, Heide,
Kornaue, Felsland), derselbe Low-Poly-Stil im warmen Licht, dieselbe Kartentisch-Oberfläche.

Woran sich das Spielgefühl orientiert (Mattis): an den großen Aufbau- und Echtzeit-Strategiespielen – ein Dorf, das
aus dem Nichts wächst, Träger auf den Wegen, eine Welt, in der man gern zusieht; dazu das Gefühl eines
Fantasy-Strategiespiels: **Völker, die sich deutlich unterscheiden**, und ein **klarer militärischer Teil** mit
Kaserne, Waffen und mehreren Truppenarten. Übernommen wird nur dieses Gefühl. Namen, Völker, Einheiten, Gebäude,
Grafik, Karten und Bedienung sind eigene: Die Völker sind die vier von Inselvölker, die Truppen entstehen aus den
fünf Rohstoffen, und geführt wird mit Zeigen und Bannern statt mit Auswahlrahmen.

Eigener Kern der Bedienung: **zeigen statt einzeln führen.** Man wählt keine einzelnen Arbeiter aus und zieht keine
Auswahlrahmen. Man zeigt auf einen Baum und drückt „Schicken“ – das Dorf schickt den nächsten freien Insulaner.
Das geht mit Maus, Controller, Tastatur und Finger gleich gut und passt zur Regel „ein Joy-Con muss reichen“.

## Kamera

Mattis, 24.12.2026 nach den ersten Mockups: „Kamera höher“ – erhöhter, leicht schräger Blick über ein größeres
Stück Land, nicht nah am Boden.

- Neigung 38° bis 70° (nie flach am Boden, nie die senkrechte Draufsicht des Bretts), Abstand 22 bis 175
  (weit genug, um das ganze Land zu überblicken),
  Start 52° und 62: Man sieht das Dorf samt den angrenzenden Landschaften. Frei schwenken, drehen, zoomen.
- Fahrten sind weich (`scripts/dorf/d_kamera.gd`): Tasten und Sticks fahren sanft an und gleiten aus, das Bild
  folgt dem Ziel ohne Sprung, Doppelklick und Heimweg sind kurze Fahrten mit sanftem Anfang und Ende. Am Rand
  des Landes und an den Grenzen von Neigung und Zoom läuft die Fahrt aus, statt anzuschlagen. Die Kamera sinkt
  nie in den Boden, und kein Hügel schiebt sich zwischen Kamera und Blickpunkt.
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
selbst, weitere kann man schicken (bis 3). Wer Acker oder Pferch baut, bewirtschaftet ihn danach gleich. Die Bauzeit ist
`work` (Takte je Erbauer, 10 je Sekunde) mal `build_time` in `data/dorf.json` (2,5 seit dem 25.12.2026, Mattis: „Die
Baugeschwindigkeit ist zu hoch“): Eine Hütte braucht allein 17,5 s statt 7 s, das Wahrzeichen 65 s statt 26 s.

Geplant (Stufen 2 bis 4): Forsthaus, Ziegelei, Werkstatt (Werkzeug macht Arbeit schneller), Wege (schneller
laufen), Wachturm, Markt (Handel), Wahrzeichen je Volk als Ziel.

## Selbst gesetzt: Wege, Zäune, Mauern, Schmuck

Der Platz „Schmuck“ am Ende der Bauleiste öffnet die Schmucktafel: ein festes Raster über der Leiste, je Platz das
Bild des Teils (aus seinem Modell gerendert) und sein Preis, keine Worte. Der letzte Platz ist die Spitzhacke.

- **Wege** liegen auf einem Raster von 4 × 4: Trampelpfad (frei), Pflasterweg, Marktpflaster, Marktplatz-Mitte.
  Die Form (gerade, Kurve, Abzweig, Kreuzung, Ende) ergibt sich aus den Nachbarn. Jede Kachel schmiegt sich der
  Neigung des Bodens an. Auf Wegen laufen Insulaner schneller (Pfad 1,15-fach, Pflaster 1,3-fach).
- **Zäune, Mauern, Tore** sind Abschnitte von 4 Länge, frei gesetzt und in Achtelschritten gedreht. Ein neuer
  Abschnitt rastet an das Ende eines stehenden (auch über Eck), Pfeiler rasten auf ein Ende. Die Enden stehen auf
  dem Boden, die Pfosten bleiben senkrecht. Zäune sind bisher Zierde: Niemand wird aufgehalten.
- **Schmuck** aus der Dekor-Bibliothek: Brunnen, Bank, Marktstände, Fahne, Wegweiser, Pflanzkübel, Blumenbeet,
  Vorräte, Vogelscheuche. Fackel, Laterne und Lagerfeuer leuchten bei Nacht (höchstens 10 echte Lichter, der Rest
  glüht nur). Einzelteile stehen auf dem tiefsten Punkt ihres Platzes.
- Bezahlt wird sofort, ohne Baustelle. Das Teil bleibt am Zeiger; wer „Setzen“ gedrückt hält und zieht, legt Wege
  und Abschnitte fort. Die Spitzhacke nimmt eigene Teile weg und gibt den Preis zurück. Ein neues Haus verdrängt
  den Weg darunter; auf Zaun und Schmuck lässt sich kein Haus setzen.
- Überall im Land erlaubt, nicht nur am Dorfplatz. Nicht auf Gebäuden, Quellen, zu steilem Hang.
- Befehle im Regelkern: `decor [typ, x, z, rot]`, `path [art, cx, cz]`, `raze ["d", nr]` / `raze ["w", cx, cz]`,
  einrasten über `snap_decor()`. Teile, Maße und Preise in `data/dorf.json` (`decor`, `decor_order`); Schmuck und
  Wege stehen im Spielstand.

## Leben in der Welt (Animationen)

Mattis: „vielfältige Animationen“ – Insulaner und Welt sollen leben, Low Poly, aber abwechslungsreich.

- Insulaner (Figuren-Bibliothek): je Arbeit eine eigene Bewegung mit Werkzeug (Axt am Baum, Hacke am Fels, Spaten
  in der Grube, Sichel im Korn, Schere am Schaf, Hammer am Bau), Schritte passend zum Weg, Tragen mit der Kiepe auf
  dem Rücken, wechselnde Ruheposen, weiches Überblenden zwischen den Tätigkeiten.
- Der Schlag zählt: Späne, Splitter und Staub fliegen im Aufprall (0,63 des Durchlaufs), der Baum ruckt im selben
  Moment und klingt dann aus.
- Welt: Bäume wiegen sich und fallen; Staub am Bau; Rauch aus den Schornsteinen; Halme und Fahne im Wind; Schafe
  grasen; Vögel kreisen über dem Wald.
- Tageszeit und Wetter (Wetter-Bibliothek, die eine Lichtstimmung der Szene): Der Tag dauert zehn Minuten, die Nacht
  anderthalb und wird nie schwarz; Fenster und Fackeln gehen in der Dämmerung an. Das Wetter wechselt in fester Folge
  (klar, wolkig, Regen, Nebel); Regen macht Boden und Dächer dunkel. Uhrzeit und Wetter stehen im Spielstand. Beides
  ist bisher Stimmung ohne Wirkung auf die Regeln.
- Boden bei Nacht und Regen (26.12.2026, Mattis: „fast schon wie stillstehendes Wasser“): Der Boden trägt eine matte
  Struktur in der Farbe selbst (Grasbüschel, Krumen), nachts kräftiger; das Relief im Licht gibt es nur bei hohem
  Taglicht, nachts ist das Gras erdiger statt türkis, und nass dunkelt der Boden selbst ab (ohne Schimmer, die
  Struktur bleibt). Richtwerte als Konstanten in `scripts/dorf/look.gd` (`STRUKTUR_TAG`, `STRUKTUR_NACHT`,
  `FLECKEN_NACHT`, `RELIEF_NACHT`, `ERDIG_NACHT`, `NASS_HELL`, `LICHT_TIEF`, `LICHT_HOCH`). Vergleichsbilder und
  Messwerte: `tools/dorf_boden_shots.tscn`, `tools/dorf_boden_bogen.py`.
- Tiere (Tier-Bibliothek): Rehe, Hirsche, Wildschweine und Füchse im Wald, Ziegen, Murmeltiere und ein Adler am
  Fels, Hasen, Rebhühner, Bienen auf Wiese und Korn, Kaninchen und Krähen auf der Heide. Sie weichen den Insulanern
  und fliehen, wenn ein Baum fällt. Am fertigen Acker picken Hühner, am Pferch steht ein Esel.
- Dorfbild (Dekor-Bibliothek): Der Vorrat liegt hinter dem Dorfplatz, je Ware ein Stapel in drei Größen.
  Trampelpfade führen vom Dorfplatz zu jedem Gebäude und liegen auf Bodenhöhe (Zierde; gelaufen wird frei).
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

## Nachbarn: Computer-Dörfer

- Auf der Karte gründen bis zu vier Plätze je ein eigenes Dorf (Dorfplätze im Ring, jedes mit eigener Wiese und
  eigenen Landschaften). Computer bauen ihres selbst auf: sammeln, Hütten, Acker und Pferch, wachsen
  (`scripts/dorf/d_bot.gd`). Noch ohne Kampf und ohne Blick auf die Nachbarn.
- Er spielt über dieselben Befehle wie ein Mensch, fragt vorher `why_not` und kennt keinen Zufall.
- Drei Stufen, nur über Werte in `dorf.json` (`bot.<Wert>.<Stufe>`):

| | Leicht | Mittel | Schwer |
| --- | --- | --- | --- |
| Dorfgröße (Bewohner) | 14 | 22 | 30 |
| neuer Bewohner alle | 60 s | 40 s | 25 s |
| denkt alle | 8 s | 4 s | 2 s |
| Acker und Pferch ab | 9 | 7 | 6 Bewohnern |
| zweites Lager | nein | nein | ja |
| Schmiede, Kaserne, Wächter | keine | 2 Wächter | 4 Wächter |
| schmückt sein Dorf | nein | ja | ja |
| Ausbau danach | nein | 8 Teile, Wege, Fackeln | 16 Teile, Wege, Fackeln |
| Vorrat: Sparschwelle / Obergrenze | 30 / 60 | 40 / 80 | 50 / 100 |

- Er baut großzügig (Gassen zwischen den Häusern) und nur im eigenen Land.
- **Das fertige Dorf** (Befund: Im Schwer-Dorf standen nach 30 Minuten 23 von 30 Bewohnern untätig am Dorfplatz, der
  Vorrat wuchs ohne Ende auf über 400): Ab der Sparschwelle sammelt nur noch einer je Rohstoff, ab der Obergrenze
  niemand mehr. Aus dem Überschuss baut der Computer weiter aus – Pflasterwege vom Dorfplatz zu jedem Haus, eine
  Fackel an jeder Hütte, Marktstände, Fahne, Lagerfeuer, Bänke, Vorräte. Wer dann frei ist, hat Feierabend: Er
  schlendert zwischen Hütten, Lager, Brunnen, Bank und Feuer, statt am Dorfplatz zu stehen (`DGame._leisure`, nur
  in Computer-Dörfern, vermerkt als `auto` am Spieler und im Spielstand). Bei Menschen warten die Freien weiter
  sichtbar am Dorfplatz, dort sucht man sie.
- Messen: `godot --headless --audio-driver Dummy --path . -s res://tools/dorf_bot_sim.gd -- --minuten=30 --welten=2`
  druckt je Stufe Bewohner, Gebäude, Wächter, Schmuck, Wege, Freie (davon am Dorfplatz) und Vorrat.
- Menü: „Aufbau (Vorschau)“ öffnet eine feste Tafel – Nachbarn (0 bis 3), Stufe der Nachbarn, Volk, Tempo,
  „Neues Dorf gründen“; liegt ein Dorf im Spielstand, steht „Dorf fortsetzen“ oben und ist vorgewählt. Der
  Spielstand merkt sich Nachbarn und Stufe.
- Test: `tests/dorf_bot_test.gd` (Stufen in mehreren Welten, Laden, vier Dörfer, Feierabend); Messlauf: `tools/dorf_bot_sim.gd`.

## Zu zweit an einem Rechner (geteilter Bildschirm)

- Im Menü „Aufbau (Vorschau)“ stellt die Zeile **Spieler** 1 oder 2 Menschen ein. Zu zweit gründet jeder sein eigenes
  Dorf; die Nachbarn kommen dazu (höchstens vier Dörfer).
- Das Bild teilt sich in zwei Hälften nebeneinander. Jede hat ihren eigenen Blick (`world.add_view`), ihre Leiste,
  ihr Fadenkreuz und ihre Kamerasteuerung (`d_steuerung.gd` `devices`). Die Oberfläche wird in der Hälfte so weit
  verkleinert, dass die feste Leiste ganz hineinpasst; die Knöpfe stehen in jeder Hälfte an ihrem festen Platz.
- Die erste Hälfte spielt das Gerät, das gestartet hat (Tastatur und Maus oder ein Controller). Die zweite zeigt eine
  Figur mit Plus und „A“, bis ein anderes Gerät eine Taste drückt – dieses spielt dann dort. Die Maus gilt nur in der
  Hälfte der Tastatur.
- Pause, Speichern, Uhr, Welt und Ton gehören dem Bildschirm, der die Partie führt (`d_screen.gd`); die zweite Hälfte
  ist ein weiterer `DScreen` mit `host`, der Partie und Welt mitbenutzt. Online gibt es den geteilten Bildschirm nicht.
- Test: `tests/dorf_screen_test.gd` `_sofa`; Bilder: `tools/dorf_sofa_shots.tscn`.

## Bedienung mit Finger und Controller

- **Finger** (Handy, Tablet, Browser): Das erste Tippen auf ein Ziel zeigt es (goldener Ring), das zweite schickt
  einen Insulaner. Mit einem Bauteil in der Hand setzt das erste Tippen den Grundriss, das zweite baut. Ein Finger
  ziehen fährt die Kamera, zwei Finger zoomen und drehen, Doppeltippen fährt heim; nichts davon löst etwas aus.
- Statt der Tastenhinweise stehen rechts über der Leiste feste Fingerknöpfe: Zurück, Drehen, Abrufen. Jeder hat
  seinen Platz und erscheint nur, wenn er etwas tut (`d_hud.gd` `FINGER_CMDS`, mindestens 44 Punkte, im
  Layout-Check). Was schon gezeigt ist, bestätigt das nächste Tippen auch nach einem Fingerknopf.
- **Controller**: Y öffnet die Leiste, Richtungen wählen, A nimmt und setzt, LB/RB drehen, A schickt an das Ziel im
  Fadenkreuz, X ruft ab, B zurück; die Hinweise zeigen die Tasten des Geräts in der Hand.
- Tests: `dorf_screen_test` `_touch_play`, `_pad_play`.

## Online

- In der Online-Lobby wählt der Gastgeber den Modus mit ◀ ▶; nach Klassisch, Archipel und Aufbau steht **Aufbau NEU**
  (nur mit `--dev`). Jeder Mensch gründet sein Dorf, Computer füllen freie Plätze.
- Der Host rechnet die Partie (scripts/net/net_dorf.gd) und schreibt jeden ausgeführten Befehl und jeden Zeitschritt
  mit (`d_game.gd` `journal`). Der Gast spielt die Mitschrift auf seinem Abbild nach (`d_replica.gd`); das Dorf kennt
  nach dem Anlegen der Welt keinen Zufall, also entsteht derselbe Stand. Kommazahlen in Befehlen gehen auf 1/1024
  gerundet über die Leitung, der Host rechnet ab Beginn mit den Zahlen, die der Gast aus dem Text liest.
- Befehle des Gastes sind Wünsche: Der Host prüft sie mit `why_not` und führt sie aus. Alle 2,5 Sekunden geht eine
  Prüfsumme mit; weicht der Gast ab, holt er sich den ganzen Stand neu.
- Online steht die Uhr nie still (auch nicht im Menü), es wird nicht gespeichert und es gibt keinen geteilten
  Bildschirm. Reißt die Leitung eines Gastes ab, baut ein Computer sein Dorf weiter, bis er zurück ist.
- Tests: `dorf_tests` `_test_online`, `_test_online_start` (Mitschrift über Text, Prüfsummen, kaputte Nachrichten);
  `tests/dorf_online_test.tscn` (zwei echte Prozesse, Lobby, Abbruch und Rückkehr; im Nachtlauf).

## Handel unter den Dörfern

- Ein Dorf bietet allen Nachbarn **5 Stück einer Ware gegen 5 einer anderen** an (`dorf.json` `trade.lot`). Wer
  zuerst annimmt, bekommt es. Je Dorf steht höchstens ein Angebot; es verfällt nach 45 Sekunden
  (`trade.offer_seconds`) oder sobald der Anbieter das Gebotene nicht mehr hat. Bezahlt wird erst beim Handel.
- Platz **„Handel“** in der Leiste (vor „Schmuck“) öffnet die Handelstafel am Ort der Schmucktafel, ohne Worte:
  oben die Angebote der Nachbarn (Wappen, Gabe → Wunsch; gesperrt, wenn man nicht zahlen kann), rechts oben das
  eigene mit Kreuz zum Zurückziehen; darunter die Reihe „ich gebe“ und die Reihe „ich will“. Gabe wählen, dann
  Wunsch – das Angebot steht. Eine Marke am Platz zeigt, wie viele Nachbarn gerade anbieten.
- Computer nehmen ein Angebot an, wenn ihnen das Gebotene fürs Ziel fehlt oder unter ihrer Sparschwelle liegt und
  vom Verlangten nach dem Ziel noch zwei Lose übrig sind. Sie bieten selbst an (Mittel alle 90 s, Schwer alle 45 s,
  Leicht nie; `bot.offer_gap`): Überschuss gegen das, was dem Ziel fehlt oder unter der halben Sparschwelle liegt.
- Befehle im Regelkern: `offer [gabe, wunsch]`, `accept [dorf]`, `withdraw []`; das Angebot steht im Spielstand.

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
| Schwenken | Linksziehen (greift den Boden), Zeiger am Bildrand | WASD / Pfeile | linker Stick (stufenlos), Steuerkreuz | ein Finger ziehen |
| Drehen, Neigen | Rechts- oder Mittelziehen, Umschalt/Strg + Rad (drehen) | Q / E (Achtel) | rechter Stick: quer drehen, hoch / runter neigen | zwei Finger drehen |
| Zoom | Rad (auf die Stelle unter dem Zeiger) | Bild auf / ab, H / N | LT / RT stufenlos, LB / RB in Stufen | zwei Finger |
| Hinfahren | Doppelklick auf freien Boden | – | – | – |
| Zurück zum Dorf | Doppelklick mit der mittleren Taste | Pos1, Q halten | LB halten | Doppeltippen |
| Bauleiste | Klick auf den Platz | Y, dann links / rechts, Enter | Y, dann links / rechts, A | Tippen |
| Schmucktafel | Klick auf „Schmuck“, Klick aufs Teil | Platz „Schmuck“, dann Pfeile, Enter | Platz „Schmuck“, dann Steuerkreuz, A | Tippen |
| Weg oder Zaun fortlegen | Linke Taste halten und ziehen | Enter halten und schwenken | A halten und schwenken | – |
| Setzen, Drehen, Abbrechen | Linksklick, Q / E, Rechtsklick | Enter, Q / E, Esc | A, LB / RB, B | Tippen, Knopf, Knopf |
| Pause | – | Tab, Esc | Start, B | Knopf |

Die Belegung ist die übliche und dieselbe wie im übrigen Spiel (LB / RB zoomen, LB halten zeigt die
Gesamtansicht, hier das eigene Dorf). Mit einem Bauteil am Zeiger drehen LB / RB bzw. Q / E das Bauteil. Ein
einzelner, quer gehaltener Joy-Con hat keinen zweiten Stick: SL / SR zoomen in Stufen, SR halten macht aus dem
Stick den Kamerastick (drehen, neigen). Die Tasten in der Hinweiszeile heißen wie auf dem Gerät in der Hand
(Xbox, PlayStation, Switch). Code: `scripts/dorf/d_steuerung.gd`, Test: `tests/dorf_kamera_test.tscn`,
Film der Fahrten: `tools/dorf_kamera_film.tscn` und `tools/dorf_kamera_film.py`.

Die Oberfläche: oben links Vorrat (fünf Münzen) und Insulaner (alle / Schlafplätze, daneben die Freien als hohle
Figur), unten mittig die Bauleiste mit festen Plätzen (Bild und Kosten, keine Worte), rechts über der Leiste die
Tasten (dort verdecken sie keinen Platz). Am
Ziel unter dem Zeiger ein kleines Schild: Rohstoff, Rest, Arbeitsplätze. Keine Erklärtexte im Spiel. Kein Knopf
bewegt sich (Test `dorf_screen_test`, „Plätze der Leiste unverändert“).

## Räuberlager und Gelände

Neutrale Gegner, ohne Glück: Alles folgt aus Startwert und Uhr, Host und Gäste rechnen gleich (`d_game.gd`, Abschnitt
„Räuberlager“; Werte in `data/dorf.json` unter `bandits`).

- **Stufe** im Aufbau-Menü, Zeile „Räuber“: Keine, Leicht, Mittel (Vorgabe), Schwer. Leicht: zwei Lager, kleinere
  Trupps, die seltener kommen und weniger mitnehmen; Schwer: vier Lager, größer, häufiger, gieriger.
- **Lager** liegen weit weg von allen Dorfplätzen auf ebenem, freiem Boden (drei graue Zelte, Feuer, Beutesäcke).
  Im Lager baut man nicht. Lager, Hügel und Teiche haben je einen eigenen Zufall: Die übrige Welt bleibt gleich.
- **Raubzug**: Nach etwa drei Minuten zieht ein Trupp (alle Räuber bis auf einen) zum nächsten Dorf in Reichweite,
  der Reihe nach. Am Dorfplatz nimmt er vier vom größten Vorrat und trägt es ins Lager. Stehen mindestens so viele
  Wächter zu Hause (kein Banner gesetzt), wie der Trupp Räuber hat, zieht er leer ab.
- **Sanfte Steigerung**: Ein Lager, das fünf Minuten steht, holt sich einen Räuber mehr; ab dann nimmt der Trupp fünf.
- **Räumen**: Sammelbanner ans Lager (höchstens 10 m weg), die Wächter ziehen hin und zermürben es; je mehr Wächter,
  desto schneller. Die Beute (Grundbeute und alles Gestohlene) geht an das Dorf mit den meisten Wächtern dort. Ein
  belagertes Lager schickt keinen Trupp los; ein geräumtes bleibt als kalte Feuerstelle liegen, dort darf man bauen.
- **Ton**: Warnung, wenn ein Trupp auf das eigene Dorf zieht; Abwehr und Räumen klingen nach Sieg.
- **Gelände**: Hügel (sanfte Kuppen, oben bebaubar) und kleine Teiche (Wasser, Schilf am Ufer). Im Teich baut man
  nichts, Wege und Schmuck auch nicht; Insulaner laufen am Ufer entlang. Gebäude prüfen wie immer die Neigung unter dem
  Grundriss, sie sitzen nie schief im Hang.
- Lager liegen anfangs im Nebel (siehe „Nebel“). Später: der Kampf-Schalter (friedlich schaltet die Räuber ab).

Bilder: `entwuerfe/abend_1712/dorf_kern/lager.png`, `lager_trupp.png`, `gelaende_teich.png`, `gelaende_huegel.png`
(`tools/dorf_gelaende_shots.tscn`).

## Nebel

- Jeder Spieler hat sein eigenes Raster (4 m je Feld, `d_game.gd` Abschnitt „Nebel“): Anfangs ist nur die Lichtung um
  den eigenen Dorfplatz offen. Bewohner sehen 10 m weit, Wächter 14 m, Gebäude ihren Grundriss und 8 m darum
  (`fog` in `data/dorf.json`). Was einmal gesehen ist, bleibt offen. Folgt nur aus dem Stand: Host und Gäste rechnen
  gleich, der Nebel steht im Spielstand (alte Stände erkunden vom heutigen Stand aus neu).
- Ansicht: eine weiche Wolkendecke über allem Unerkundeten (Netz über dem höchsten Boden, Dichte aus einem kleinen Bild
  je Nebelfeld, langsam wogend). Lager, Nachbardörfer und Quellen darunter sind nicht zu sehen.
- Im Nebel lässt sich nichts anwählen und nichts bauen. Das Sammelbanner darf hinein: So erkunden die Wächter, etwa
  den Weg zu einem Räuberlager.
- Zu zweit an einem Rechner: Was einer gesehen hat, ist für beide offen (eine Welt, eine Wolkendecke).
- Computer-Dörfer sehen alles (ihr Plan kennt keinen Nebel).

Bild: `entwuerfe/abend_1712/dorf_kern/nebel.png`.

## Siegziel

- Zeile „Ziel“ im Aufbau-Menü: Frei (Vorgabe, kein Ende), Wahrzeichen (wer es zuerst fertig baut), Großes Dorf 20/30/40
  (zuerst so viele Bewohner), Reiches Dorf 100/150/200 (zuerst so viel im Vorrat), Räuber vertrieben (nur mit Räubern:
  sind alle Lager geräumt, gewinnt, wer die meisten geräumt hat). Schwellen unter `goals` in `data/dorf.json`.
- Regelkern (`d_game.gd`, „Siegziel“): `goal`, `goal_n`, `winner`; geprüft in jedem Schritt, Gleichstand: der kleinere
  Platz. Gewonnen ist einmal, danach läuft die Partie frei weiter. Im Stand und in der Prüfsumme; online gleich.
  Weitere Ziele (etwa „Letztes Volk übrig“ mit dem Kampf-Schalter) kommen in `GOALS`, `_goal_winner` und in die
  Menüliste `test_setup.gd GOALS` dazu.
- Siegertafel (`d_hud.gd`): großes Wappen mit Lorbeer, Name des Siegers (Computer nur mit Wappen), zwei feste Knöpfe
  Weiterbauen und Hauptmenü (Maus, Finger, Controller: links/rechts, A; B heißt Weiterbauen). Solange sie steht, nimmt
  sie jeden Klick und jede Taste.

Bild: `entwuerfe/abend_1712/dorf_kern/sieg.png`.

## Tag, Nacht und Wetter

- Die Uhr gehört dem Regelkern (`d_game.gd`, „Himmel“): Tageszeit und Wetter folgen aus dem Takt (`sky` in
  `data/dorf.json`: Morgen 6 Uhr, Abend 21 Uhr, 10 Minuten Tag, 1,5 Minuten Nacht, feste Wetterfolge). So sehen alle
  an allen Geräten denselben Himmel, und im Stand geht er weiter. Die Ansicht (`d_world.gd hour`) liest nur ab;
  Stellen (`hour = …`, `weather_load`) stellt die Uhr der Partie. In der Pause steht die Zeit.
- Leichte Wirkungen, für alle gleich: nachts dauert jeder Arbeitsgang 15 % länger, im Regen geht man 10 % langsamer,
  im Nebel sieht man 20 % weniger weit.

## Kampf-Schalter und Anführer

- Zeile „Kampf“ im Aufbau-Menü: Friedlich (keine Räuber, keine Anführer), Räuber (Vorgabe), Räuber und Nachbarn.
  `d_game.gd fight`, Werte unter `combat` in `data/dorf.json`. Die Zeile „Räuber“ wählt weiter die Stufe.
- Mit Kampf hat jedes Volk genau einen Anführer (Helden-Bibliothek `scripts/aufbau/inhalt/helden`: `Held.mesh`,
  `Held.staerke`, `Held.transform`). Er steht bei den Wächtern, folgt dem Banner (so lässt sich auch ohne Kaserne
  erkunden), braucht kein Bett und fällt nie. Seine Stärke wirkt in seinem Umkreis, gleiche Stärken zählen nicht
  doppelt: Schildwart (Bergvolk) – Wächter wehren 25 % stärker ab; Fahrtenführer (Seefahrerbund) – Wächter greifen
  20 % stärker an; Pfadmeister (Waldläufer) – selbst 20 % schneller und 30 % weitsichtiger; Marktmeister
  (Handelsliga) – ein Bau, der in seiner Nähe fertig wird, gibt 15 % der Kosten zurück.
- Kraft: Wächter 10, Anführer 15. Räuber wehren sich: Alle fünf Sekunden fällt ein Belagerer zurück (wird wieder
  freier Bewohner, die Waffe ist weg), solange die Räuber (10 je Mann) stärker sind als die Abwehr der Belagerer. Ein
  Trupp zieht leer ab, wenn die Abwehr zu Hause mindestens so stark ist wie er.
- Räuber und Nachbarn: Steht das Banner nah am Dorfplatz eines Nachbarn, wandern alle zehn Sekunden zwei Waren von
  seinem größten Vorrat herüber – wenn die Angreifer stärker sind als seine Wächter zu Hause; sonst fällt ein
  Angreifer zurück. Niemand verliert sein Dorf; ein Ziel „Letztes Volk übrig“ hat in `GOALS` Platz, wenn es später
  Eroberung gibt.
- Ton: Rückzug, wenn ein eigener Wächter fällt; Warnung, wenn man geplündert wird; Sieg beim Plündern.

Bild: `entwuerfe/abend_1712/dorf_kern/anfuehrer.png`.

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

## Völker-Identität (sichtbar, noch ohne Vorteile)

Jedes Volk ist auf den ersten Blick zu erkennen, spielt sich aber gleich (Startvorrat, Kosten, Tempo für alle
gleich; Test `_test_peoples`):

- **Farben und Bauart:** Dächer, Fahnen und Kleidung in der Volksfarbe, Holz, Putz und Stein je Volk leicht anders
  (Gebäude-Bibliothek), Figuren mit der Form des Volks.
- **Startschmuck am Dorfplatz** (`dorf.json` `start_decor`): Handelsliga Marktstand, Kisten und Fässer; Bergvolk
  Mauerpfeiler und Fackeln; Waldläufer Holzstapel, Lagerfeuer und Bank; Seefahrerbund Fahne, Laterne und Fässer.
  Er ist geschenkt: Abreißen geht, bringt aber nichts ein.
- **Wahrzeichen:** letztes Gebäude der Bauleiste (30 Holz, 20 Lehm, lange Bauzeit), je Dorf eines. Es zeigt das
  Bauwerk des Volks – Kontor, Bergfried, Hüterbaum, Leuchtfeuer – und hat keine Spielwirkung. Mittel und Schwer
  krönen ihr ausgewachsenes Dorf damit. Ob es einmal das Siegziel wird, entscheidet Mattis.
- **Wappen:** oben neben der Wehr das eigene Wappen, rechts oben je Nachbar ein fester Platz mit Wappen und
  Bewohnerzahl.

## Leichte Vorteile der Völker (eingebaut)

Je Volk genau ein kleiner Vorteil, keiner über 25 Prozent, alle Werte unter `traits` in `data/dorf.json`
(`d_game.gd`, Abschnitt „Völker“: `people_trait`, `work_ticks`, `carry`):

| Volk | Vorteil |
| --- | --- |
| Waldläufer | fällen 20 % schneller |
| Bergvolk | brechen Erz 20 % schneller, die Schmiede arbeitet 20 % schneller |
| Handelsliga | Träger tragen eins mehr (5 statt 4) |
| Seefahrerbund | sehen 25 % weiter (Nebel), Wächter marschieren 15 % schneller |

Das gilt auch für Computer-Dörfer, und es ist im Stand und online gleich. Die Anführer (Helden-Bibliothek) kommen mit
dem Kampf-Schritt dazu.

## Vier Völker mit eigenem Charakter (geplant)

Bisher unterscheiden sich die Völker in Farbe, Form und Bauart der Häuser. Geplant ist je Volk ein eigener Zug, der
aus seinem Namen folgt und das Spiel anders anfühlen lässt, ohne die Regeln zu verdoppeln:

| Volk | Charakter | Vorteil im Dorf | Eigene Truppe (später) |
| --- | --- | --- | --- |
| Waldläufer | leben vom Wald | fällen schneller, Bäume wachsen nach | Bogenschützen aus dem Unterholz |
| Bergvolk | Stein und Erz | mehr Erz je Gang, Schmiede arbeitet schneller | schwere Schildträger |
| Handelsliga | Markt und Wege | tauscht Waren am Markt günstiger, Träger tragen mehr | Söldner gegen Münzen |
| Seefahrerbund | Entdecker im Binnenland | sehen weiter, Wächter marschieren schneller | Kundschafter |

Dazu denkbar: je Volk eine Anführerfigur, die man wie das Banner führt (Entscheidung offen, siehe unten). Namen,
Werte und Aussehen entstehen hier; nichts davon stammt aus einem anderen Spiel.

## Stufen

1. **Vorschau (erledigt):** Welt mit Landschaften, hohe Kamera, Ernten und Tragen, Bauen, Wachsen, Oberfläche,
   Speichern, Schmiede, Kaserne, Wächter, Banner. Ein Dorf, ein Mensch.
2. **Inhalt aus den Bibliotheken (erledigt):** Gebäude je Volk, Quellen mit Abbau-Stufen, weites Land, Gebäude
   bündig auf Fundamenten, Figuren, Tageszeit und Wetter, Tiere, Vorräte und Pfade.
3. **Ziviler Kreislauf rund machen:** Ziel der Partie (Wahrzeichen), Forsthaus und Nachwachsen, Ziegelei und
   Werkzeug als Ketten, Markt, Zäune und Wege zum Selbersetzen, wortlose Einführung in Bildern, Ton.
4. **Militär:** Wachturm, zwei bis drei Truppenarten aus Waffen plus einer zweiten Ware, Gegner und Kampf nach
   Mattis' Entscheidung, mehrere Trupps mit je eigenem Banner.
5. **Völker:** die Züge aus der Tabelle oben, je Volk eine eigene Truppe, vielleicht ein Anführer.
6. **Mehrere Dörfer:** Computer in drei Stufen (erledigt, siehe „Nachbarn: Computer-Dörfer“), online über die bestehende Leitung, Handel.
7. Politur; der alte Brett-Aufbau wird gelöscht.

## Entscheidungen für Mattis

1. **Mehrere Menschen an einem Gerät.** Entschieden und gebaut: geteilter Bildschirm zu zweit (siehe oben), mehr
   Menschen online.
2. **Ziel der Partie.** Wahrzeichen als Erster fertig bauen (wie im Archipel) oder Punkte wie klassisch oder
   freies Bauen ohne Ende. Empfehlung: Wahrzeichen, dazu ein freier Modus ohne Ziel.
3. **Militär: gegen wen und wie.** Mattis will Kaserne, Waffen und Soldaten. Offen: Gegner (wilde Räuber aus dem
   Wald, die Dörfer der Mitspieler oder beides) und Kampf (Wachen wehren selbsttätig ab oder man führt Trupps in
   den Angriff). Empfehlung: zuerst Räuber aus dem Wald und selbsttätige Abwehr, Angriff auf Mitspieler später
   als eigene Entscheidung.
4. **Anführer je Volk.** Eine besondere Figur je Volk, die man wie das Banner führt und die Trupps in ihrer Nähe
   stärkt – ja oder nein? Empfehlung: erst nach dem Kampf entscheiden, wenn man sieht, ob er fehlt.
5. **Völker-Vorteile.** Sollen sich die vier Völker im Spiel unterscheiden (Tabelle oben) oder nur im Aussehen?
   Empfehlung: ja, je ein kleiner Vorteil und eine eigene Truppe.
6. **Tag, Nacht und Wetter.** Bisher nur Stimmung. Sollen sie etwas bewirken (nachts schlafen, Regen lässt Korn
   wachsen)? Empfehlung: Stimmung lassen, höchstens Räuber bei Nacht.
7. **Name** des Modus (Arbeitsname „Aufbau“).

## Dateien

| Teil | Datei |
| --- | --- |
| Werte | `data/dorf.json` |
| Regelkern ohne Anzeige | `scripts/dorf/d_game.gd` |
| Welt (Gelände, Wald, Gebäude, Insulaner, Kamera) | `scripts/dorf/d_world.gd` |
| Kamera (Fahrten, Grenzen) und Steuerung (Maus, Tasten, Controller, Finger) | `scripts/dorf/d_kamera.gd`, `scripts/dorf/d_steuerung.gd` |
| Mitschnitt aller Funktionen (Drehbuch, Beschriftung, Schnitt) | `tools/dorf_film.gd`, `tools/dorf_film.json`, `tools/dorf_film.py` |
| Modelle aus dem Code (Figuren, Quellen, Banner) | `scripts/dorf/d_mesh.gd` |
| Gebäude (Bibliothek, Bauart je Volk) | `scripts/aufbau/inhalt/gebaeude/gebaeude.gd` |
| Quellen mit Abbau-Stufen, Bewuchs, Bodenfarben, Wind (Bibliothek) | `scripts/aufbau/inhalt/biome/` |
| Insulaner, Wächter, Last (Bibliothek) | `scripts/aufbau/inhalt/figuren/` |
| Tageszeit, Wetter, Himmel, Fackeln (Bibliothek) | `scripts/aufbau/inhalt/wetter/` |
| Vorräte, Pfade (Bibliothek) | `scripts/aufbau/inhalt/dekor/` |
| Wild und Hoftiere (Bibliothek) | `scripts/aufbau/inhalt/tiere/` |
| Musik im Dorf, Wunschliste für Töne | `docs/aufbau_toene.md` |
| Bildschirm (Eingaben, Uhr) | `scripts/dorf/d_screen.gd` |
| Oberfläche | `scripts/dorf/d_hud.gd` |
| Spielstand | `scripts/dorf/d_save.gd` |
| Computer-Dörfer (Plan, Stufen) | `scripts/dorf/d_bot.gd`, Messlauf `tools/dorf_bot_sim.gd` |
| Regeltests | `tests/dorf_tests.gd` |
| Test der Computer-Dörfer | `tests/dorf_bot_test.gd` |
| Test am Bildschirm | `tests/dorf_screen_test.tscn` |
| Standbilder | `tools/dorf_shots.tscn` |
| Standbilder der Runde 2 (Streifen unter dem Bild) | `tools/dorf_runde2.tscn` |

Starten: `godot --path . -- --dev`, Hauptmenü **Aufbau (Vorschau)**.

Tests (CI-Reihe „aufbau“):

```
godot --headless --audio-driver Dummy --path . -s res://tests/dorf_tests.gd
godot --headless --audio-driver Dummy --path . -s res://tests/dorf_bot_test.gd
godot --headless --audio-driver Dummy --path . res://tests/dorf_screen_test.tscn
```

Standbilder (mit Fenster): `godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_shots.tscn -- --out=<ordner>`
