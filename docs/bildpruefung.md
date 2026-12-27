# Bildprüfung: Golden-Bilder und Layout-Matrix

Beide nutzen denselben festen Rundgang `tools/bilder_tour.gd` (28 Bildschirme): Hauptmenü, Modus-Karten, Neues Spiel, Online,
Testpartie, Optionen (Anzeige, Tasten), Erfolge, Anleitung, Lobby, klassische Partie (Spiel, Kosten, Pause, Handel,
Gegenvorschlag, Abwurf, Sturm versetzen, Zugwechsel, Angebot, Sieg), Hauptmenü mit Spielstand, Laden, Archipel
(Start, Händler, Handel, Werkbank, Pause, Siegtafel). Feste Seeds (7), feste Völker, feste Bildrate.
Beides braucht ein Fenster: auf diesem Rechner immer `--screen 1` (Dell).

## Golden-Bilder (Bildvergleich)

    godot --path . --audio-driver Dummy --screen 1 --fixed-fps 60 --resolution 1280x720 res://tests/golden_test.tscn

- Referenzen: `tests/golden/<name>.webp` (verlustfrei, 1280×720, Deutsch, UI und Schrift 100 %). Der Ordner trägt
  eine `.gdignore`, Godot importiert die Bilder nicht.
- Vergleich (`tools/golden.gd`): Ein Bildpunkt weicht ab, wenn ein Farbkanal um mehr als 24 abweicht; ein Bild ist
  gleich, solange höchstens 0,05 % der Bildpunkte abweichen. Exit-Code 0 = gleich, 1 = Abweichung, 2 = falscher
  Aufruf (ohne Fenster, ohne `--fixed-fps 60`, andere Größe/Sprache).
- Bei Abweichung: `golden_<name>_neu.png` und `golden_<name>_diff.png` (Referenz blass, Abweichung rot) in
  `../entwuerfe/golden_diff` (oder `-- --out=<ordner>`). Auch knapp bestandene Bilder werden dort abgelegt.
- Gewollte Änderung am Aussehen: Referenzen bewusst erneuern und mit committen:

      godot --path . --audio-driver Dummy --screen 1 --fixed-fps 60 --resolution 1280x720 res://tools/golden_update.tscn [-- --only=hauptmenue,lobby]

- Was den Rundgang ruhig hält: `--fixed-fps 60` (jeder Schritt genau 1/60 s), feste Seeds, Testpartie mit festem
  Zufall, Protokoll vor jedem Bild aufgefüllt (es gibt Zeilen sonst nach Wanduhr frei), Würfel-Hinweis und
  Fähigkeitsringe für das Bild ruhig gestellt (pulsieren sonst nach Wanduhr), Funken der Ereignis-Bänder entfernt
  (globaler Zufall), feste Speicherzeit für „Spiel laden“.
- Gemessen 24.12.2026: 10 Läufe hintereinander, 10 × 28 Bilder ohne Abweichung über der Grenze, stärkste
  Abweichung 0,009 % (Kantenglättung der 3D-Szene), die meisten Bilder bitgenau. Gegenprobe (falsche Referenz)
  schlägt mit 20,7 % fehl. Lauf ≈ 32 s.
- Referenzen sind Windows-Bilder dieses Rechners; unter Linux (CI, xvfb) nur als Hinweis mit Differenzbildern.

## Layout-Matrix

    python tools/layout_matrix.py [--jobs 2] [--quick] [--out <ordner>]

Läuft den Rundgang mit `--audit` für alle Bildschirme × Deutsch/Englisch × UI 100/125 % × Schrift 100/130 % ×
1280×720 / 1920×1080 / 2560×1080 (21:9) / 960×540 (32 Läufe, mit 2 Fenstern ≈ 10 min) und fasst zusammen
(`<out>/zusammenfassung.txt`, Exit-Code 1 bei Befunden). Je Bildschirm geprüft:

- `tools/text_fit.gd`: Text abgeschnitten, aus dem Bild oder aus seiner Tafel ragend, deutscher Text bei Englisch.
- `tools/layout_audit.gd`: Überdeckung von Knöpfen, Texten, Wappen, Münzen und Zahlen (verdeckt durch eine
  bildschirmfüllende Überblendung oder ein Textschild zählt nicht; gewollte Fälle mit Meta `overlap_ok`),
  Knöpfe mindestens 22 × 22 Bildpunkte im Fenster (Meta `tiny_ok` für Ausnahmen), Fokus sichtbar auf höchstens
  einer Fläche (außer Lobby, Zugwechsel, Angebot, Erfolgsmeldung). Text muss ganz in seiner Tafel liegen, auch
  innerhalb ihrer zweiten Linie (gewollte Fälle mit Meta `frame_ok`).

Mit `--long` laufen alle Bildschirme mit den längsten Texten: Namen mit 24 Zeichen, „Version 0.9.0 (Build 999)“ und dem
Speicherhinweis des Browsers.

Die selbst gezeichnete Leiste des Aufbaus prüft `tests/dorf_text_test.tscn` (Reihe `dorf_text`): `d_hud.gd` und `d_chat.gd`
führen beim Zeichnen Buch über Tafeln, Texte und Zeichen, `find_text_faults` wertet es aus. Mit Fenster und
`-- --shots=<ordner>` entstehen dabei Bilder.

Die Bilder jeder Kombination liegen mit im Ausgabeordner (`<größe>_<sprache>_ui<n>_t<n>_<bildschirm>.png`).
