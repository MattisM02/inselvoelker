---
name: Inselvölker
description: Oberfläche eines gemütlichen Brettspiels am Fernseher – Holz, Messing und Pergament im warmen Licht.
colors:
  holz-dunkel: "#24170f"
  holz: "#3b2718"
  holz-hell: "#5a3d26"
  holz-fokus: "#6b4a2c"
  panelrand: "#8a6a3f"
  messing: "#b08d4a"
  messing-hell: "#d9b978"
  messing-dunkel: "#6e5427"
  pergament: "#f1e4c6"
  pergament-matt: "#cdb991"
  papier: "#e8d3a4"
  tinte: "#1b120b"
  gold: "#cfae62"
  fokus-text: "#ffeeb8"
  gold-glanz: "#ffd873"
  laterne: "#ffe2c0"
  warnung: "#d98c63"
  bestaetigung: "#97b980"
  rot: "#b8402f"
  gruen: "#6f9e57"
typography:
  titel:
    fontFamily: "InselTitel (Cinzel Decorative Bold, Ziffern aus Alegreya)"
    fontSize: "46px"
    fontWeight: 700
  display:
    fontFamily: "InselTitel"
    fontSize: "36px"
    fontWeight: 700
  ueberschrift:
    fontFamily: "InselTitel"
    fontSize: "30px"
    fontWeight: 700
  gross:
    fontFamily: "Alegreya"
    fontSize: "26px"
    fontWeight: 760
  zwischenueberschrift:
    fontFamily: "Alegreya"
    fontSize: "22px"
    fontWeight: 560
  text:
    fontFamily: "Alegreya"
    fontSize: "19px"
    fontWeight: 560
    fontFeature: "lnum"
  klein:
    fontFamily: "Alegreya"
    fontSize: "16px"
    fontWeight: 560
    fontFeature: "lnum"
rounded:
  xs: "5px"
  s: "8px"
  m: "10px"
  l: "12px"
spacing:
  xs: "4px"
  s: "6px"
  m: "8px"
  l: "12px"
  xl: "16px"
  xxl: "24px"
components:
  knopf:
    backgroundColor: "#4f3621"
    textColor: "{colors.pergament}"
    rounded: "{rounded.m}"
    padding: "6px 8px"
  knopf-fokus:
    backgroundColor: "{colors.holz-fokus}"
    textColor: "{colors.fokus-text}"
  knopf-gedrueckt:
    backgroundColor: "{colors.holz-dunkel}"
  knopf-gesperrt:
    backgroundColor: "{colors.holz-dunkel}"
    textColor: "{colors.pergament-matt}"
  menueknopf:
    backgroundColor: "#4f3621"
    textColor: "{colors.pergament}"
    typography: "{typography.gross}"
    rounded: "{rounded.l}"
    size: "300px 56px"
  hauptknopf:
    backgroundColor: "{colors.messing}"
    textColor: "{colors.tinte}"
    rounded: "{rounded.m}"
  listenzeile:
    backgroundColor: "{colors.holz-hell}"
    textColor: "{colors.pergament}"
    typography: "{typography.zwischenueberschrift}"
    rounded: "{rounded.m}"
    height: "42px"
    padding: "4px 12px"
  listenzeile-gewaehlt:
    backgroundColor: "{colors.holz-fokus}"
    textColor: "{colors.fokus-text}"
  tafel:
    backgroundColor: "{colors.holz}"
    textColor: "{colors.pergament}"
    rounded: "{rounded.l}"
    padding: "18px 26px"
  plakette:
    backgroundColor: "{colors.holz-dunkel}"
    textColor: "{colors.pergament}"
    typography: "{typography.zwischenueberschrift}"
    rounded: "{rounded.l}"
    padding: "1px 6px"
  karte:
    backgroundColor: "{colors.papier}"
    textColor: "{colors.tinte}"
    rounded: "{rounded.s}"
---

# Design System: Inselvölker

Quelle im Code: `scripts/ui/ui_theme.gd` (alle Werte dieser Datei stehen dort als Konstanten). Diese Datei beschreibt die Oberfläche (2D); Brett, Figuren, Licht und Wasser stehen in `docs/stil.md`. Alle Maße in Pixel bei 720 Zeilen; größere Fenster skalieren das Bild mit.

## Overview

**Leitbild: „Die Spielschachtel am Kamin“**

Die Oberfläche ist das Zubehör eines handgemachten Brettspiels: Tafeln aus dunklem Holz mit Messingkante und Beschlägen, Karten und Zettel aus Pergament, Meldungen als Stoffband. Das Brett ist die Bühne; die Oberfläche liegt am Rand, ist klein, fest und ruhig. Vier Leute sitzen drei Meter vor dem Fernseher und halten Controller: alles Gewählte ist das Hellste im Bild, nichts steht unter 16 Punkt, Bilder ersetzen Sätze.

Stil des Spiels (fest, keine Stil-Schalter): Low Poly, warmes Licht, Pastell und gedeckt, mittelalterlich-gemütlich, keine schwarzen Konturen. Nicht gewollt: Neon, reine Primärfarben, Glas, Chrom, kühle Schatten, Comic-Konturen, Text-Wüsten, springende oder wachsende Knöpfe.

**Merkmale:**
- Holz trägt, Pergament zeigt, Messing rahmt, Gold wählt.
- Jede Fläche hat feste Lage und Größe; Zustand ändert nur Farbe, Rand, Schein.
- Ein Baustein je Aufgabe, in beiden Spielen (klassisch und Archipel) derselbe.
- Sieben Schriftgrößen, drei Eckradien, drei Dauern.

## Colors

Warmes Braun als Grund, helles Creme als Schrift, Messing und Gold als einzige Schmuckfarben; Rot und Grün nur als Auskunft.

### Primary
- **Gold** (`GOLD`): Rand und Schein des Gewählten, Titel, Zeiger. Sparsam: nie als Fläche, nie für Fließtext.
- **Fokus-Text** (`FOCUS_TEXT`): Schrift auf einer gewählten Fläche (Knopf, Zeile, Spieler am Zug, Sieger).
- **Gold-Glanz** (`GOLD_BRIGHT`, Glanzpunkt `GOLD_GLINT` #fff3c4): Ring „Fähigkeit bereit“, Stern. Nie Text.

### Secondary
- **Messing** (`BRASS`, hell `BRASS_LIGHT`, dunkel `BRASS_DARK`): Kanten von Tafeln, Knöpfen, Plaketten, Karten; Eckbeschläge; Fläche des Hauptknopfs.

### Tertiary
- **Rot** (`RED`): fehlender Rohstoff, Minus, Verfallenes, volles Lager. Überall derselbe Ton.
- **Grün** (`GREEN`): Plus auf Pergament.
- **Warnung** (`WARN`) und **Bestätigung** (`OK`): dieselbe Auskunft als Schrift auf Holz (heller, damit lesbar).
- **Laterne** (`LANTERN`): Lichtschein hinter Menüs, Fokusrand auf Karten im Handel, Aufleuchten nach einer Änderung.

### Neutral
- **Holz dunkel / Holz / Holz hell** (`WOOD_DARK`, `WOOD`, `WOOD_LIGHT`): Grund, Tafel, Knopf. Fokusfläche `#6b4a2c`.
- **Panelrand** (`PANEL_BORDER`): Rand schlichter Tafeln, Trennlinien.
- **Pergament** (`PARCHMENT`): Schrift auf Holz, helle Flächen. **Pergament matt** (`PARCHMENT_DIM`): Nebentext.
- **Papier** (`PAPER`): Karten und Zettel, damit sie sich von Pergament-Flächen abheben.
- **Tinte** (`INK`): Schrift auf Pergament und Papier.
- **Abdunkelung** (`SCRIM`, Holz dunkel mit 80 % Deckkraft): hinter jeder Tafel, die über dem Spiel liegt. Leichte Stufe (`SCRIM_LIGHT`, 58 %) für Tafeln, die man nur ansieht und gleich wieder schließt (Verlauf, Volkskarte, Namenseingabe). Nie reines Schwarz.
- **Nicht verfügbar**: Bild mit `OFF_TINT` einfärben, Schrift `TEXT_OFF`. Leere Münze der Rohstoffspalte: `COIN_EMPTY` (#5c544c), für alle Rohstoffe dasselbe Grau mit 2,4:1 auf dunklem Holz.
- **Stoff der Meldungen** (`CLOTH_INFO` #7a5a32, Fehler `CLOTH_ERROR` #8a4630) und **Ablagen im Handel** (`TRAY_GIVE` #6b4630, `TRAY_GET` #55603f).
- Volks-, Rohstoff- und Landschaftsfarben kommen aus den Daten (`data/balance.json`, `Res`) und stehen in `docs/stil.md`.

### Named Rules
**Die Regel vom hellsten Gewählten.** Was gewählt ist, hat den höchsten Kontrast im Bild (Fokus-Text 6,7:1), nie mattes Gold auf hellem Holz.

**Die Regel vom einen Rot.** Rot heißt „fehlt“ oder „weniger“ und ist immer `RED`. Dazu kommt immer ein Zeichen (Menge, Strich, Haken); Farbe allein trägt nie eine Auskunft.

## Typography

**Titelschrift:** InselTitel (Cinzel Decorative Bold ohne Ziffern; Ziffern aus Alegreya fett).
**Textschrift:** Alegreya variabel, Gewicht 560, fett 760, Versalziffern. Symbole aus Noto Sans Symbols 2.

### Hierarchy
- **Titel** (46, `FONT_SIZE_TITLE`, Gold mit Tintenumriss): Spielname, Kopf eines Menüs.
- **Display** (36, `FS_DISPLAY`): Titel eines großen Ereignis-Bands, Eingabefeld für Namen.
- **Überschrift** (30, `FS_HEADING`): Kopf einer Tafel, Abdeckbild beim Zugwechsel.
- **Groß** (26, `FS_LEAD`, fett): Text auf Menüknöpfen, große Zahlen, Namen auf Tafeln.
- **Zwischenüberschrift** (22, `FS_SUBHEAD`; Zahlen fett `FS_NUMBER`): Listenzeilen, Kopf einer Gruppe, Zahlen auf Plaketten.
- **Text** (19, `FS_BODY`): Fließtext, Hinweise, Tastenhinweise.
- **Klein** (16, `FS_SMALL`): Nebentext, Beschriftungen, Protokoll. Kleinste Schrift im Spiel (`MIN_FONT`).

Selbst gezeichneter Fließtext (`_draw`) bekommt 3 Pixel Zeilenabstand über `UITheme.para` (`LINE_GAP`), wie ihn Labels selbst mitbringen; ohne ihn steht die gekürzte Textschrift Zeile auf Zeile.

Aufruf immer `UITheme.fs(UITheme.FS_…)`: Die Option „Schriftgröße“ wirkt darüber. Ausnahme ist Schrift, die in ein festes Feld eingepasst wird (`fit_text`, Zahl auf einer Münze); sie darf zwischen den Stufen liegen, nie unter 16.

### Named Rules
**Die Sofa-Regel.** Nichts steht unter 16 Punkt bei 720 Zeilen.

## Layout

- Bezugsgröße 1280 × 720; das Fenster skaliert. Geprüft wird in 1280 × 720 und 1920 × 1080, dazu Schrift 130 %.
- Breiter als 16:9 (21:9, 32:9): Die Spieloberfläche steht mittig in 16:9, mindestens 1280 breit (`UITheme.hud_inset`), die Insel in derselben Lage wie bei 16:9, links und rechts nur Meer. Ist die Oberfläche schmaler als 1280 (UI-Größe 110/125 %), werden Hand und Aktionsleiste gemeinsam verkleinert. Kleinstes Fenster 960 × 540. Geprüft in `layout_test` (`test_odd_screens`) und mit `tools/aufloesung_shots.tscn`.
- Abstände im Raster 4 · 6 · 8 · 12 · 16 · 24 (`GAP_XS` bis `GAP_XXL`): zwischen Zeilen 6, zwischen Teilen einer Zeile 8, zwischen den Teilen einer Tafel und zwischen Karten einer Reihe 12, zwischen Gruppen 16, zwischen Knöpfen einer Entscheidung 24. Feste Kompositionen im Spiel (Spielertafel, Leiste, Hand) sind auf den Pixel eingepasst und behalten ihre Maße.
- Listenzeilen sind 42 hoch (`ROW_H`), mit Bild 50 (`ROW_H_ICON`). Menüknöpfe 300 × 56.
- Spiel: Spielertafeln links oben (236 × 94), Protokoll rechts oben (256 breit), Hand unten links, Aktionsleiste unten rechts, Tastenhinweise darunter. Maße in `scripts/ui/hud.gd`.
- Am Zug: Die Tafel ist eingerückt, trägt Beschläge und einen Rahmen in Volksfarbe mit mindestens 3:1 auf Holz (`Hud._turn_frame`; dunkle Volksfarben werden dafür aufgehellt), der Name steht in Fokus-Text. Der Rahmen am Zug ist immer deutlicher als der matte Messingrand der wartenden Tafeln (2:1).
- Schrift, die frei über dem Brett steht (Tastenzeile im Spiel), liegt auf einem weichen Verlauf aus dunklem Holz am unteren Bildrand (`UITheme.bottom_shade`, 64 hoch, unten 66 %), nie in einem Kasten.
- Menüs (Hauptmenü und Pause gleich, 23.12.2026): Listen und Sicherheitsfragen stehen links in derselben Spalte (`MenuList.SIDE_LEFT`/`SIDE_W`), rechts bleibt die Insel bzw. das Brett sichtbar (in der Pause leichtere Abdunkelung rechts); große Tafeln (Optionen, Regeln, Spielstände, Code-Eingabe) stehen mittig. Jede Menütafel ist `MenuList.dialog()` (480 breit, Zeilen mittig). Sicherheitsfragen: die sichere Wahl („Nein, …“) zuerst und gewählt. Fußzeile unten mit `KeyHints.fill_pairs` (Auswählen · Zurück), anklickbar; B, Esc und Rechtsklick gehen überall eine Seite zurück, auf der ersten Pausenseite heißt das „Weiter“. Seitenwechsel: nur Einblenden (`UITheme.fade_in`, T_STD). Auf der Hauptseite fragt Zurück „Spiel beenden?“ (Fußzeile „Beenden“); „Nein“ oder ein zweites Zurück führt auf den Knopf zurück, auf dem man stand.
- Was gerade nichts bewirkt, tritt zurück und wird beim Blättern übersprungen: freie Plätze unter „Spiel laden“ (Deckkraft 55 %, Links/Rechts und Maus gehen daran vorbei), Computer-Plätze bei „Wer spielt welches Volk?“ (Wappen `OFF_TINT`, Name matt). Die Fußzeile nennt nur Tasten, die auf dieser Seite etwas tun (Statistik ohne „Blättern“).
- Tabellen (Siegtafel, Statistik): Kopfzeile matt und klein, Zahlen mittig in festen Spalten. Die Zeile, um die es geht (Sieger), liegt auf einem Band wie eine Listenzeile (`row_box(false)`); eine Summenzeile trennt ein Strich in `BRASS_DARK` (2).
- Wechselnder Text steht in festen Zeilen (`fit_text`, `fixed_slot`, `reserve_lines`); etwas ausblenden heißt `modulate.a = 0`, nicht `visible = false`.

## Elevation & Depth

Zwei Ebenen: das Spiel und Tafeln darüber. Tiefe entsteht durch weiche braune Schatten und die Abdunkelung, nie durch Unschärfe oder Glas.

**Schatten:**
- Tafel (`frame_box`): 8 weich, 4 nach unten, Braun mit 55 % Deckkraft.
- Knopf (`button_box`): 4 weich, 3 nach unten, Braun mit 50 %. Gedrückt: 1 weich, 1 nach unten. Gesperrt: kein Schatten.
- Fokus: statt Schatten ein goldener Schein (8 weich, ohne Versatz, Gold mit 35 %).
- Plakette: 3 weich, 2 nach unten, Schwarz mit 35 %.
- Schrift auf Holz: 1 Pixel Schatten nach rechts unten, Schwarz mit 35 %.

## Shapes

- Ecken: 5 (`R_XS`: Marken und Schildchen unter 24 Höhe), 8 (`R_S`: Karten, Kacheln, Tasten der Bildschirmtastatur), 10 (`R_M`: Knöpfe, Rahmen, Zeilen), 12 (`R_L`: Tafeln, Menüknöpfe, Plaketten). Rund sind nur Medaillons, Münzen und Tastenbilder.
- Ränder: 2 in Ruhe (`BORDER`), 3 im Fokus oder als Akzent (`BORDER_FOCUS`), 4 für Festgelegtes (`BORDER_SET`: gewählte Kachel, Spieler bereit); der Rand wächst nach innen, die Fläche bleibt gleich groß.
- Tafeln tragen vier Messing-Beschläge in den Ecken (`studs`).
- Bilder ohne schwarze Kontur; Symbole der Oberfläche dürfen eine feine dunkle Linie in Eigenfarbe tragen.

## Components

### Knopf (`UITheme.button_box`, Basisknopf `wood_button.gd`)
Holz mit Messingkante. Zustände: Ruhe (Holz, Messingrand 2), Hover und Fokus gleich (Fläche `#6b4a2c`, Goldrand 3, goldener Schein, Schrift Fokus-Text, im Menü eine goldene Raute links), gedrückt (im selben Bild `PRESS_SHADE`, Schrift 2 tiefer, hellt in 0,12 s auf; Bildkacheln des Archipels genauso), gesperrt (Holz dunkel, matter Rand, kein Schatten, Schrift matt). Lage und Größe ändern sich in keinem Zustand.

### Hauptknopf (`UITheme.primary_box`)
Messingfläche mit Tintenschrift für den einen Schritt, der weiterführt („Zug beenden“). Fokus: helles Messing, Pergamentrand. Je Tafel höchstens einer. Fehlt noch eine Eingabe, ist er kein Hauptknopf, sondern grau (Deckkraft 45 %, Schrift matt) und bleibt erreichbar: Ein Druck sagt, was fehlt („Verbinden“ in der Code-Eingabe wird erst mit vollem Code zu Messing).

### Code-Felder (`code_entry.gd`)
Ein Code fester Länge steht in einzelnen Feldern (44 × 50, Abstand 8, Gruppen durch einen Strich getrennt): getippt Papier mit Tintenschrift (wie eine Karte), leer dunkles Holz mit mattem Rand, das nächste Feld mit Goldrand. Kein Platzhalter-Text aus Strichen. Die Zeile hat feste Größe; der lange Ersatzcode steht an derselben Stelle in einer Plakette.

### Listenzeile (`UITheme.row_box`, `row_button_box`, Listen `menu_list.gd`, `options_list.gd`)
Feste Höhe, in Ruhe dezent (Holz hell 35 %, feiner Rand), gewählt wie ein Knopf im Fokus. Die Zeile, die eine Tafel abschließt („Weiter“), sieht auch ungewählt wie ein Knopf aus. Druck: `press_flash.gd`. Ein Wert zum Umschalten steht in einem Feld fester Breite (`value_cell.gd`, 176, lange Werte 224): Pfeil links, Wert mittig, Pfeil rechts. Die Pfeile stehen in allen Zeilen einer Tafel untereinander und bleiben stehen, wenn der Wert wechselt; nur das Pfeilpaar der gewählten Zeile ist hell, die anderen matt.

### Tafel (`UITheme.menu_panel`, `frame_box`)
Dunkles Holz, Rand in Messing, Gold oder Volksfarbe, Beschläge, weicher Schatten. Über dem Spiel immer mit Abdunkelung (`SCRIM`) dahinter.

### Plakette (`UITheme.plaque_box`)
Symbol und Zahl auf dunklem Holz mit Messingrand (Siegpunkte: Goldrand), feste Breite.

### Stoffband (`event_ribbon.gd`)
Meldungen, Hinweise, Ereignisse: Band mit Schwalbenschwanz, Medaillon, Titel in der Titelschrift, darunter eine Holzleiste mit Kurztext. Keine Kästen für Meldungen. Das kleine Band über der Leiste weicht einem offenen Fenster (Handel, Karten, Auswahl) nach oben aus und liegt nie auf dessen Text.

### Karte und Münze (`game_card.gd`, `res_coin.gd`)
Karten auf Papier mit Messingrand, Ecken 8; gewählt: Goldrand 3 außen herum. Leer oder gesperrt: `OFF_TINT`. Zahl auf heller Scheibe mit Goldrand.

### Tastenhinweise (`key_hints.gd`, `button_glyph.gd`)
Tastenbild passend zum Controller, daneben kurzer Text. Standard: Bild 26 (`KEY_GLYPH`), Schrift Text (19). Auf Vollbild-Tafeln (Hauptmenü, Lobby, Platzwahl, Abdeckbild, Angebot): Bild 30 (`KEY_GLYPH_LARGE`). In engen Tafeln im Spiel (Handel, Rohstoffwahl, Namenseingabe): Bild 22 (`KEY_GLYPH_SMALL`), Schrift Klein (16). Die Schrift ist immer die des Spiels, auch auf Ebenen ohne Thema. Nie Tasten als Wort im Satz („A drücken“). Die Beschriftung beginnt groß wie auf Knöpfen („Auswählen“, „Zurück“, „Mehr, weniger“); das setzt `ControllerType.hint_pairs` selbst, die Grundschreibweise im Code bleibt klein. Es steht immer nur eine Tastenzeile im Bild: Unter der Pause blendet das Spiel seine eigene aus (`hud.cover_hints`).

### Aktionsleiste: gewollter Unterschied
Klassisch Holzknöpfe mit gezeichnetem Symbol (`action_bar.gd`), im Archipel Bildkacheln (`a_action_bar.gd`). Nicht angleichen, auch nicht in Maßen (Mattis, 20.12.2026).

## Motion

Drei Dauern für alles, was die Oberfläche selbst bewegt: 0,12 s (`T_FAST`: Druck, Loslassen, Aufblitzen), 0,2 s (`T_STD`: Ein- und Ausblenden, Seitenwechsel, Blättern), 0,45 s (`T_SLOW`: Bewegung über eine Strecke). Aufleuchten nach einer Änderung klingt 0,9 s ab (`T_FLASH`). Kurve: Quad, auslaufend; hin und zurück: Sinus, ein- und auslaufend. Tafeln öffnen nur mit Einblenden: Menüseiten und der Verlauf in `T_STD`, Fenster im Spiel (Handel, Karten, Abwurf, Rohstoffwahl) und die Volkskarte in `T_FAST` (`UITheme.fade_in`); löst ein Fenster ein anderes ab, steht es sofort da. Eingaben gelten vom ersten Bild an. Eigene Dauern haben nur Abläufe mit Dramaturgie (Stoffband, Klau-Minispiel, Werkbank, Siegtafel, Würfel). „Bewegung reduzieren“ blendet nur. Bewegt werden Farbe, Helligkeit und Deckkraft; Lage und Größe von Bedienflächen nie.

## Sound

Menütöne spielt `Audio` selbst zu jedem Eingabebefehl (`UI_SOUNDS`): Bewegen `ui_move` (leicht variiert), Bestätigen `ui_confirm`, Zurück `ui_back`, alle 6 dB leiser. Nicht erlaubt: `not_allowed`; abgelehnt im Handel: `trade_no`. Bildschirme rufen diese Töne nicht selbst auf, außer sie schalten `auto_ui` ab (Lobby: Beitritt `join`, Austritt `leave`, bereit `ready`, Start `start`).

## Do's and Don'ts

### Do:
- **Do** Farben, Größen, Ecken und Dauern aus `UITheme` nehmen; ein neuer Wert kommt zuerst dorthin.
- **Do** Schrift als `UITheme.fs(UITheme.FS_…)` setzen.
- **Do** für Fehlendes `RED` nehmen und ein Zeichen dazu.
- **Do** Tafeln über dem Spiel mit `SCRIM` hinterlegen.
- **Do** Tastenhinweise mit `KeyHints` bauen.
- **Do** neue Bausteine für beide Spiele in `scripts/ui` anlegen.

### Don't:
- **Don't** Knöpfe, Zeilen oder Kacheln durch Fokus, Hover, Druck oder Text bewegen oder vergrößern.
- **Don't** Schrift unter 16 setzen.
- **Don't** `Color("#…")` in einer Oberflächen-Datei schreiben, außer in gezeichneten Bildern (Symbole, Schilder).
- **Don't** die klassische Aktionsleiste an die Bildkacheln des Archipels angleichen.
- **Don't** schwarze Konturen, Glas, Unschärfe oder kühle Schatten einführen.
- **Don't** einen Stil-Schalter anbieten.
