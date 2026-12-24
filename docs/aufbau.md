# Aufbau (dritter Modus, Vorschau)

Arbeitsname „Aufbau“ (den endgültigen Namen wählt Mattis). Eigener Modus in Inselvölkers Welt: dasselbe Brett,
aber niemand würfelt – Insulaner gehen sichtbar aufs Feld und tragen Rohstoffe heim, alle bauen gleichzeitig.
Stand Phase 2 (24.12.2026): spielbarer Prototyp, ein Mensch gegen drei Computer. Noch nicht im normalen Menü.

## Starten

`godot --path . -- --dev`, im Hauptmenü **Aufbau (Vorschau)** (der Eintrag erscheint nur mit `--dev`).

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
| Baustellen, Wahrzeichen | `scripts/aufbau/b_sites.gd` |
| Regeltests (CI-Reihe „aufbau“) | `tests/aufbau_tests.gd`, `tests/aufbau_screen_test.tscn` |
| Simulation (Dauer, Siegquote) | `tests/aufbau_sim.gd` |
| Standbilder einer Partie | `tools/aufbau_shots.tscn` |

Klassisch und Archipel bleiben unberührt: Der Aufbau liest deren Bausteine (Brett, Brett-Ansicht, Kartentisch-
Zeichnung, Münzen, Töne), ändert sie aber nicht.

## Messwerte (24.12.2026, 200 Partien, vier Computer „Mittel“, Normalbrett)

`godot --headless --audio-driver Dummy --path . -s res://tests/aufbau_sim.gd -- 200 medium`

Dauer 13–27 Minuten, Mitte 20 · Handelsliga 24 % · Bergvolk 23 % · Waldläufer 28 % · Seefahrerbund 27 %.

## Offen (Phase 3 und 4)

Online und Sofa mit eigenem Cursor je Spieler, Computer in drei geprüften Stufen, Handel mit Mitspielern,
Speichern, Anleitung in Bildern, Felder reagieren (Stümpfe, gemähte Streifen), Golden-Bilder und Layout-Matrix,
Wahrzeichen je Volk als Modell.
