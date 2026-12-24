# Aufbau (dritter Modus, Vorschau)

Arbeitsname „Aufbau“ (den endgültigen Namen wählt Mattis). Eigener Modus in Inselvölkers Welt: dasselbe Brett,
aber niemand würfelt – Insulaner gehen sichtbar aufs Feld und tragen Rohstoffe heim, alle bauen gleichzeitig.
Stand Phase 3 (24.12.2026): gegen Computer und online mit mehreren Menschen. Noch nicht im normalen Menü.

## Starten

`godot --path . -- --dev`, im Hauptmenü **Aufbau (Vorschau)** (der Eintrag erscheint nur mit `--dev`).

Online (ebenfalls nur mit `--dev`): **Online spielen → Online hosten**, als Modus **Aufbau (Vorschau)** wählen; in
der Lobby wechselt Spieler 1 den Modus auch mit ◀ ▶. Gäste treten wie immer mit dem Einladungscode bei und
brauchen `--dev` nicht.

## Online

Dieselbe Leitung wie Klassisch und Archipel (`scripts/net/*`: Code, Verschlüsselung, Zustellsicherung, Lobby,
Wiederverbinden). Neu ist nur die Übertragung der Partie, weil der Aufbau in Echtzeit läuft:

- **Der Host führt die Partie.** Er schreibt mit, was geschieht: jeden Befehl (wer, was, wo), jeden Zeitschritt
  und die Zufallszahlen, die dabei gezogen wurden. Diese Mitschrift geht an alle Gäste (rund 70 Bytes je Sekunde).
- **Gäste spielen sie nach.** Jeder Gast hat ein Abbild der Partie (`b_replica.gd`) und führt dieselben Schritte
  in derselben Folge aus. Er zieht nie selbst Zufall und kennt den Zufallsstand des Hosts nicht.
- **Befehle der Gäste sind Wünsche.** Der Host prüft Name, Angaben und Regeln (`BGame.why_not`) und führt aus oder
  lehnt ab; ein Gast kann nur für seinen eigenen Platz wünschen. Das Ergebnis kommt mit der Mitschrift zurück.
- **Prüfsumme alle 5 Sekunden Spielzeit.** Weicht ein Abbild ab, holt sich der Gast den ganzen Stand neu (derselbe
  Weg wie nach einem Abbruch).
- **Abbruch:** Der Platz bleibt reserviert, ein Computer (Mittel) vertritt den Gast, an seiner Tafel steht eine
  Sanduhr. Beim Gast steht unten „Verbindung unterbrochen – verbinde neu …“. Zurück bekommt er den ganzen Stand
  und spielt selbst weiter.
- **Die Uhr läuft für alle.** Online hält das Menü die Partie nicht an (es heißt dort „Menü“ statt „Pause“).
- **Startplätze:** Jeder setzt selbst; wer 45 Sekunden nichts tut, für den setzt der Computer.
- **Ende:** Der Gastgeber wählt Revanche oder Lobby, die Gäste gehen mit; ein Gast kann ins Hauptmenü.
- Mehrere Menschen am Gerät des Hosts spielen mit (siehe Sofa), jeder auf seinem Platz.

## Sofa: mehrere Menschen an einem Gerät

Jeder Mensch hat seinen eigenen Cursor, seinen eigenen Bauring und seine eigene Handelstafel; alle spielen
gleichzeitig. Geräte lassen sich mischen: Tastatur (mit Maus) und Controller.

- **Cursor:** trägt Form und Farbe des Volks (farbenblind sicher) und rastet nur an den eigenen Plätzen. Die
  Rastpunkte sind in der Farbe des Volks.
- **Geräte:** Jedes Gerät führt nur seinen Platz. Die Maus gehört zur Tastatur. Ein Gerät ohne Platz kann nur das
  Menü öffnen.
- **Geteiltes Gerät:** Teilen sich mehrere Plätze ein Gerät, führt es einer davon; **RT** (Taste **N**) gibt es an
  den nächsten weiter. Der ruhende Cursor ist blass. Bei den Startplätzen führt automatisch, wer dran ist.
- **Feste Plätze:** Rechts steht je Mensch ein Knopf für die Fähigkeit (übereinander, in Sitzfolge), darunter der
  Handel. Handelstafeln haben je Platz eine feste Stelle (zwei nebeneinander, darüber die nächsten zwei) und tragen
  das Wappen. Nichts davon bewegt sich.
- **Startplätze:** Die Tafel dessen, der gerade setzt, leuchtet.
- **Pause** öffnet jedes Gerät; sie schließt Bauring und Handel aller. **Ende:** Die Tafel nennt den Sieger beim
  Namen.

Im Code: `b_screen.hands` hält je Mensch einen Eintrag; `_use(i)` lädt eine Hand, danach meinen `me`, der Cursor
und die Felder der Oberfläche diesen Platz. Die Oberfläche zeichnet der Reihe nach jede Hand.

## Computer in drei Stufen

Der Computer spielt denselben Plan auf jeder Stufe (wachsen, Siedlung, Stadt, Wahrzeichen, Weg zum besten freien
Platz); die Stufen unterscheiden sich in Werten aus `data/aufbau.json` (`bot.<Wert>.<Stufe>`):

| Wert | Leicht | Mittel | Schwer | Bedeutung |
|---|---|---|---|---|
| `think_seconds` | 9 | 4 | 2 | so oft denkt er nach |
| `actions` | 1 | 1 | 3 | so viel baut er je Nachdenken |
| `trade_gap` | 200 s | 60 s | 0 | Wartezeit zwischen zwei Tauschen: Leicht lässt Rohstoffe lange liegen |
| `trade_finish` | – | – | ja | tauscht erst, wenn das Ziel damit bezahlt ist, dann alles auf einmal |
| `storm_guards` | 0 | 3 | 0 | Wächter gegen den Sturm (bringt Mittel oft die Stärkste Wache) |
| `offer_gap` | nie | 90 s | 20 s | Abstand zwischen zwei Angeboten an die Mitspieler; annehmen können alle drei |

Gemessen (24.12.2026, je Paarung 48 Partien, zwei Plätze je Stufe, Sitzfolge und Völker wechseln):
Schwer gegen Leicht 77 % der Siege · Schwer gegen Mittel 73 % · Mittel gegen Leicht 63 %.
(Gemessen mit Handel unter Spielern. Wer oft 1:1 anbietet, spart den teuren Tausch bei der Bank: Darum bietet
„Schwer“ alle 20 Sekunden an, „Mittel“ alle 90, „Leicht“ nie.)
`tests/aufbau_stufen_test.gd` prüft das in der CI-Reihe „aufbau“ (Schwellen 70 / 62 / 55 %).

Was die Messung auch zeigte: Den größten Unterschied macht, wie gut einer tauscht. Wer bei jedem Nachdenken 4:1
tauscht, verliert gegen den, der wartet; wer fast nie tauscht, verliert gegen beide. Zwei naheliegende Kniffe für
„Schwer“ (Insulaner vor dem Sturm umsetzen, im Endspurt die Stärkste Wache holen) brachten in je 96 Partien nichts
und sind darum nicht eingebaut.

Selbst messen: `godot --headless --audio-driver Dummy --path . -s res://tests/aufbau_sim.gd -- stufen 96`

## Handel unter Spielern

Regelkern (`b_game.gd`): Befehle `offer [gibt, will]`, `accept [Platz des Anbieters]`, `withdraw`; das Angebot steht
je Spieler in `px` (`offer_give`, `offer_get`, `offer_until`) und gehört damit zu Stand, Prüfsumme, Mitschrift,
Spielstand und Wiedereinstieg. Online sind es Wünsche an den Host wie jeder andere Befehl.

Bedienung: Die Handelstafel hat eine dritte Zeile. Links der eigene Platz (A bietet an, was oben gewählt ist;
steht schon ein Angebot, zieht A es zurück), daneben je Mitspieler ein fester Platz mit seinem Angebot aus eigener
Sicht (links, was ich gebe; rechts, was ich bekomme), blass, wenn mir das Verlangte fehlt. Mit der Maus nimmt auch
ein Klick auf das Schild am Mitspieler an. Beim Tausch fliegen beide Rohstoffe zwischen den Tafeln.

Computer: nehmen ein Angebot an, wenn ihnen das Gebotene fürs nächste Ziel fehlt und sie das Verlangte übrig haben
(Mittel und Schwer nicht von dem, dem nur noch 2 Punkte zum Sieg fehlen), und bieten selbst an, was am meisten
übrig ist, für das, was am meisten fehlt. Bilder: `tools/aufbau_handel_shots.tscn -- --out=<ordner>`.

## Golden-Bilder und Layout-Matrix

Der Rundgang `tools/bilder_tour.gd` spielt am Ende eine Aufbau-Partie an und nimmt sechs Bildschirme auf:
`aufbau_start`, `aufbau_spiel`, `aufbau_bauring`, `aufbau_handel`, `aufbau_pause`, `aufbau_siegtafel` (Referenzen in
`tests/golden/`, Vergleich mit `tests/golden_test.tscn`). Dieselben Bildschirme laufen in `tools/layout_matrix.py`
durch alle Auflösungen, Sprachen und UI-Größen. Weil das HUD selbst zeichnet (keine Controls), prüft es seine
Flächen dort selbst: `b_hud.gd layout_findings()` – alles im Bild, nichts überdeckt sich.

## Speichern und Pause

- **Spielstand:** eine Datei für die laufende Partie am eigenen Gerät (`user://saves/aufbau/partie.json`), auch
  mit mehreren Menschen. Gesichert wird von selbst: beim Start, jeden neuen Tag (höchstens ein Tag geht verloren),
  beim Verlassen und über „Speichern“ in der Pause. Ist die Partie entschieden, wird der Stand gelöscht.
- **Fortsetzen:** „Fortsetzen“ im Hauptmenü nimmt die jüngste Partie aller Modi. Der Stand merkt sich keine
  Geräte; bei mehreren Menschen wählt jeder erst seinen Platz („Wer spielt welches Volk?“).
- **Inhalt:** derselbe ganze Stand, den ein Gast beim Wiedereinstieg vom Host bekommt (Brett, Völker, Siegziel,
  Zustand), dazu der Zufall, die Plätze und die Optionen. Geladen wird über dieselbe Prüfung wie dort
  (`NetAufbau.state_ok`): Eine beschädigte oder verformte Datei baut keine Partie. Die geladene Partie spielt
  Schritt für Schritt so weiter wie die ungespeicherte (Zufall, Baufolge, Wegpunkte der Insulaner).
- **Atomar** wie die anderen Spielstände: erst Zwischendatei (zurückgelesen), der bisherige Stand wird zur
  Sicherung, dann umbenennen; eine unlesbare Datei wird beiseitegelegt, nie überschrieben.
- **Online** speichert nicht auf die Platte: Dort führt der Host die Partie, und wer die Verbindung verliert,
  steigt über die Leitung wieder ein.
- **Pause:** dasselbe Pausemenü wie in den anderen Modi, mittig: Weiter, Regeln kurz, Optionen, Speichern,
  Neu starten, Zurück zum Hauptmenü, Spiel beenden. Jedes Gerät am Tisch bedient es. Online hält es die Uhr
  nicht an.

Im Code: `scripts/aufbau/b_save.gd`; `b_screen.save_now()`, `start_loaded()`; `main._load_aufbau()`.

## Regeln (Phase 2)

- **Startplätze** reihum und zurück wie klassisch (Siedlung + Weg); die zweite Siedlung bringt je 1 Rohstoff.
- **Zeit**: feste Schritte (5 je Sekunde), ein Tag dauert 40 s bei „Normal“; die Spielgeschwindigkeit dehnt und kürzt.
- **Ernten**: Jede Siedlung beherbergt 2 Insulaner, jede Stadt 4. Ein Insulaner arbeitet auf einem Feld an seiner
  Siedlung (je Siedlung und Feld 1 Platz, Stadt 2). Eine Runde (hin, ernten, heim) dauert Grundzeit ÷ Punkte des
  Zahlenchips und bringt 1 Rohstoff. Neue Insulaner gehen von selbst aufs ergiebigste freie Feld.
- **Bauen**: Weg, Siedlung, Stadt zu den klassischen Kosten (samt Volk), sofort bezahlt; es entsteht eine Baustelle,
  die ein Insulaner fertig baut. Die Baustelle hält den Platz (Abstandsregel gilt schon für sie).
- **Wachsen**: 1 Getreide + 1 Wolle für einen Insulaner, solange ein Schlafplatz frei ist. Kein Hunger.
- **Sturm**: startet auf der Wüste, zieht jeden zweiten Tag aufs Nachbarfeld, einen Tag vorher zeigt ein Pfeil
  wohin. Unter dem Sturm wird nicht geerntet. **Wächter** (1 Wolle, 1 Getreide, 1 Erz; erntet nicht mehr) lenken
  ihn von ihren Feldern aufs nächste Feld der Vorhersage ab.
- **Punkte**: Siedlung 1 · Stadt 2 · Längster Handelsweg 2 (ab 5) · Stärkste Wache 2 (ab 3 Wächtern) ·
  Wahrzeichen 2 (an einer eigenen Stadt, eins je Volk). Wer das Ziel (Vorgabe 10) erreicht, gewinnt sofort.
- **Handel**: Bank und Häfen zu den klassischen Kursen. Kein direkter Kampf.
- **Handel unter Spielern**: Jeder kann allen ein Angebot machen, 1 Rohstoff gegen 1 anderen. Es steht 20 Sekunden
  (`offer_seconds`) als Schild unter seinen Rohstoffen; wer zuerst annimmt, bekommt es. Je Spieler ein Angebot, ein
  neues ersetzt das alte, zurückziehen geht jederzeit. Es verfällt auch, wenn der Anbieter das Gebotene ausgibt.
- **Völker**: Passiv und Schwäche aus `data/balance.json`; im Aufbau dazu (`data/aufbau.json`):
  Handelsliga – Markttag (einen Tag 1:1, bis zu 3-mal), Sturm auf eigenem Feld kostet 1 Rohstoff ·
  Bergvolk – Tiefer Stollen (eigenes Gebirge einen Tag 3-mal so schnell) ·
  Waldläufer – ernten unter dem Sturm halb so schnell weiter, Pfadfinder (nächster Weg sofort und gratis) ·
  Seefahrerbund – Fischfang (1 Getreide alle 4 Tage mit Küstensiedlung), Kaperfahrt (1 Rohstoff vom Führenden).
  Abklingzeiten in Tagen.

## Bedienung

| | Controller | Tastatur | Maus |
| --- | --- | --- | --- |
| Cursor (rastet auf Plätzen, an denen etwas geht) | Stick / Steuerkreuz | Pfeile / WASD | Zeiger |
| Ecke: Bauring · Kante: Weg · Feld: Insulaner schicken | A | Enter | Linksklick |
| Insulaner vom Feld abrufen | X | X | Rechtsklick |
| Volksfähigkeit | Y | Y | Kachel unten rechts |
| Handel | LT | H | Kachel unten rechts |
| Zoom | LB / RB | Q / E | Rad, Ziehen verschiebt |
| Zurück; ohne offenes Fenster Pause | B | Esc | Rechtsklick |
| Pause | Start | Tab | – |

Der Bauring hat feste Plätze (Siedlung, Stadt, Insulaner, Wächter, Wahrzeichen); Unmögliches ist ausgegraut mit
Schloss, Fehlendes steht rot an den Kosten.

## Dateien

| Teil | Datei |
| --- | --- |
| Werte | `data/aufbau.json` (dazu Brett, Kosten, Völker aus `data/balance.json`) |
| Regelkern ohne Anzeige | `scripts/aufbau/b_game.gd` |
| Computergegner | `scripts/aufbau/b_bot.gd` |
| Bildschirm (Eingaben, Uhr) | `scripts/aufbau/b_screen.gd` |
| Oberfläche (gezeichnet, Kartentisch) | `scripts/aufbau/b_hud.gd` |
| Insulaner (Low Poly aus dem Code, MultiMesh) | `scripts/aufbau/b_people.gd` |
| Baustellen, Wahrzeichen je Volk | `scripts/aufbau/b_sites.gd` |
| Reagierende Felder (Saum, Erntespuren, Nachfedern) | `scripts/aufbau/b_fields.gd` |
| Online: Mitschrift des Hosts, Prüfung der Wünsche, Anfangsstand | `scripts/net/net_aufbau.gd` |
| Online: Abbild beim Gast | `scripts/aufbau/b_replica.gd` |
| Regeltests (CI-Reihe „aufbau“) | `tests/aufbau_tests.gd`, `tests/aufbau_screen_test.tscn`, `tests/aufbau_net_test.gd` |
| Online mit zwei Instanzen (Nachtlauf) | `tests/aufbau_online_test.tscn` |
| Simulation (Dauer, Siegquote) | `tests/aufbau_sim.gd` |
| Standbilder einer Partie | `tools/aufbau_shots.tscn` |
| Standbilder am Sofa (drei Menschen) | `tools/aufbau_sofa_shots.tscn` |
| Spielstand | `godot --headless --audio-driver Dummy --path . -s res://tests/aufbau_save_test.gd` |

Klassisch und Archipel bleiben unberührt: Der Aufbau liest deren Bausteine (Brett, Brett-Ansicht, Kartentisch-
Zeichnung, Münzen, Töne), ändert sie aber nicht.

## Messwerte (24.12.2026, je 200 Partien, vier gleiche Computer, Normalbrett)

`godot --headless --audio-driver Dummy --path . -s res://tests/aufbau_sim.gd -- 200 hard`

| Stufe | Dauer (min) | Handelsliga | Bergvolk | Waldläufer | Seefahrerbund |
|---|---|---|---|---|---|
| Schwer | 11–24, Mitte 17 | 20 % | 26 % | 27 % | 28 % |
| Mittel | 13–29, Mitte 18 | 21 % | 23 % | 26 % | 31 % |

Zwischenstand vor dem Nachstellen (mit den Stufen, „Mittel“): Handelsliga 9–12 %, Waldläufer 39–41 %. Zwei
Änderungen brachten es zurück: Der Computer tauscht am Markttag ohne Wartezeit (vorher ließ er die Stärke der
Handelsliga liegen), und der Pfadfinder der Waldläufer lädt 4 statt 3 Tage.

## Politur (Phase 4)

- **Münzflug**: Ein Ertrag fliegt als Münze im Bogen vom Feld zur Tafel des Spielers, wartet in Symbolgröße links
  über ihrem Symbol, gleitet deckungsgleich hinein und liegt ein Bild lang genau darauf; erst dann pulsiert das
  Symbol und die Zahl zählt (`b_hud.gd`: `fly`, `flight_pose`, gemeinsame Kurven aus `scripts/view/coin_flight.gd`).
  Mehrere Münzen warten als flacher Stapel, jede geht einzeln auf, der Ton steigt an. Handel und Kaperfahrt heben
  deckungsgleich vom Symbol ab (`fly_between`). „Weniger Bewegung“: kein Flug, die Zahl zählt sofort.
- **Schriftgröße**: Die Option (100/115/130 %) wirkt im ganzen HUD. Die Flächen bleiben fest; die Münzen rücken
  auseinander (`coin_step`), lange Texte weichen in der Größe aus (`_fit`). Kleinste Schrift ist 16.
- **Reagierende Felder** (`b_fields.gd`, nur Ansicht): Das Feld unter dem Cursor trägt einen ruhig atmenden Saum in
  der hellen Farbe des Volks (am Sofa je Hand einer). Schicken, Abrufen und die eigene Ernte lassen den Saum kurz
  aufleuchten. Jede Ernte hinterlässt eine Spur ihres Geländes (Baumstumpf, Lehmgrube, geschorener Fleck, gemähter
  Streifen, Bruchsteine) und ein paar Späne in der Farbe der Ware; Spuren wachsen nach gut einem Tag zu, höchstens
  60 liegen zugleich. Ein fertiges Bauwerk federt nach, am Boden läuft ein Ring, etwas Staub steigt auf. Was beim
  Start oder Laden schon steht, bleibt ruhig. „Weniger Bewegung“: Spur und Saum ja, Späne/Federn/Staub nein.
- **Wahrzeichen je Volk** (`b_sites.gd`, Low Poly aus dem Code, je ein Netz mit Farben an den Ecken plus leuchtende
  Fenster): Handelsliga – Kontor mit Glockenturm · Bergvolk – Bergfried · Waldläufer – Hüterbaum mit Hütte ·
  Seefahrerbund – Leuchtturm. Es steht dicht neben seiner Stadt auf Land, nie auf einem der drei Wege und nicht auf
  oder vor einem Zahlenchip (`_landmark_offset`).
- Standbilder davon: `tools/aufbau_politur_shots.tscn -- --out=<ordner>` (mit Fenster).

## Offen (Phase 3 und 4)

Eine online gespeicherte Partie später fortsetzen, Anleitung in Bildern.
