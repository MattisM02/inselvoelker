---
name: Inselvölker
description: Kartentisch – die Insel liegt auf dem Tisch eines Kartenzeichners. Dunkles, gealtertes Papier mit feinen Goldlinien zum Bedienen, Pergament mit Tusche zum Lesen.
colors:
  tinte: "#1b150e"
  nachtpapier: "#30261a"
  nachtpapier-rand: "#221a11"
  mulde: "#16110b"
  leder: "#40331f"
  leder-rand: "#2f2618"
  altgold: "#c9a45c"
  goldlicht: "#ecd08f"
  goldschatten: "#8f7340"
  rahmenlinie: "#b8975a"
  blattgold: "#e0bf78"
  blattgold-rand: "#bd974e"
  tinte-auf-gold: "#2a1c08"
  pergament-hell: "#f1e6c8"
  leinen: "#c4b494"
  pergament: "#f3e9cd"
  pergament-rand: "#d8c594"
  tusche: "#2a1f14"
  sepia: "#4a3826"
  moos: "#4a5e32"
  moos-linie: "#a3b578"
  siegellack: "#923827"
  siegellack-linie: "#dc9a84"
  moosfeld: "#38452c"
  asche: "#332d24"
  asche-schrift: "#b3a58a"
  graublau: "#6b8a92"
typography:
  titel:
    fontFamily: "Cinzel (variabel, Gewicht 750, Versalien, gesperrt)"
    fontSize: "46px"
    fontWeight: 750
  display:
    fontFamily: "Cinzel"
    fontSize: "36px"
    fontWeight: 750
  ueberschrift:
    fontFamily: "Cinzel"
    fontSize: "30px"
    fontWeight: 750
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
  notiz:
    fontFamily: "Alegreya Italic"
    fontSize: "16px"
    fontWeight: 560
rounded:
  xs: "3px"
  s: "5px"
  m: "6px"
  feld: "7px"
  l: "13px"
  xl: "17px"
spacing:
  xs: "4px"
  s: "6px"
  m: "8px"
  l: "12px"
  xl: "16px"
  xxl: "24px"
components:
  knopf:
    backgroundColor: "{colors.leder}"
    textColor: "{colors.pergament-hell}"
    rounded: "{rounded.m}"
    padding: "6px 8px"
  knopf-hauptaktion:
    backgroundColor: "{colors.blattgold}"
    textColor: "{colors.tinte-auf-gold}"
  knopf-bestaetigen:
    backgroundColor: "{colors.moos}"
    textColor: "{colors.pergament-hell}"
  knopf-abbrechen:
    backgroundColor: "{colors.siegellack}"
    textColor: "{colors.pergament-hell}"
  knopf-gesperrt:
    backgroundColor: "{colors.asche}"
    textColor: "{colors.asche-schrift}"
  menueknopf:
    backgroundColor: "{colors.leder}"
    textColor: "{colors.pergament-hell}"
    typography: "{typography.gross}"
    size: "300px 56px"
  listenzeile:
    backgroundColor: "{colors.leder}"
    textColor: "{colors.pergament-hell}"
    typography: "{typography.zwischenueberschrift}"
    height: "42px"
    padding: "4px 12px"
  tafel:
    backgroundColor: "{colors.nachtpapier}"
    textColor: "{colors.pergament-hell}"
    rounded: "{rounded.l}"
    padding: "18px 26px"
  leseflaeche:
    backgroundColor: "{colors.pergament}"
    textColor: "{colors.tusche}"
  plakette:
    backgroundColor: "#33281a"
    textColor: "{colors.goldlicht}"
    typography: "{typography.zwischenueberschrift}"
---

# Design System: Inselvölker „Kartentisch“

Quelle im Code: `scripts/ui/ui_theme.gd` (Farben, Schrift, Maße, Vorlagen `KT`), `scripts/ui/kt_box.gd` (gezeichneter Rahmen) und `scripts/ui/kt_art.gd` (Symbole, Münzen, Wappenschilde, Ornamente). Beleg aller Bausteine auf einem Bild: `tools/kt_bauteile.tscn`. Diese Datei beschreibt die Oberfläche (2D); Brett, Figuren, Licht und Wasser stehen in `docs/stil.md`. Alle Maße in Pixel bei 720 Zeilen; größere Fenster skalieren das Bild mit. Der Kartentisch ersetzt seit dem 23.12.2026 den früheren Holz-und-Pergament-Stil (Freigabe Mattis; Entwurf: Designkonzept 2).

## Overview

**Leitbild: „Der Tisch des Kartenzeichners“**

Die Insel liegt auf dem Tisch eines Kartenzeichners. Was man bedient, ist sein Werkzeug: dunkles, gealtertes Papier mit feinen Goldlinien. Was man liest (Protokoll, Diagramme, Handelskarten), ist Pergament mit Tusche. Jedes Volk führt ein Wappenschild wie eine Ortsmarke auf einer Karte. Das Brett ist die Bühne; die Oberfläche liegt am Rand, ist klein, fest und ruhig. Vier Leute sitzen drei Meter vor dem Fernseher und halten Controller.

Stil des Spiels (fest, keine Stil-Schalter): Die 3D-Welt bleibt Low Poly mit warmem Licht, Pastell und gedeckt, mittelalterlich-gemütlich. Nicht gewollt: Neon, reine Primärfarben, Glas, Chrom, Unschärfe, kühle Schatten, schwarze Konturen, Nieten und dicke runde Ecken, Text-Wüsten, springende oder wachsende Knöpfe.

**Drei Regeln tragen alles:**
1. **Dunkel bedient, hell berichtet.** Tafeln und Knöpfe sind dunkel und treten hinter das Brett zurück; Pergament gibt es nur dort, wo Inhalt gelesen wird.
2. **Gold ist knapp.** Gold bekommen nur Zahlen, das Gewählte und die eine Hauptaktion. Alles andere ist Linie.
3. **Nichts bewegt sich beim Bedienen.** Zustände ändern nur Farbe und Linien.

Dazu wie bisher: ein Baustein je Aufgabe, in beiden Spielen (klassisch und Archipel) derselbe; sieben Schriftgrößen, drei Dauern.

## Colors

| Rolle | Name | Konstante | Hex |
| --- | --- | --- | --- |
| Tafel (Mitte / Rand) | Nachtpapier | `NIGHT` / `NIGHT_EDGE` (auch `WOOD`, `WOOD_DARK`) | `#30261a` / `#221a11` |
| Kopf- und Fußband, Menügrund | Tinte | `INK_BAND` | `#1b150e` |
| Vertiefung (Reiterbett, Balkenbett, Siegel) | Mulde | `HOLLOW` | `#16110b` |
| Feld in der Tafel, neutraler Knopf | Leder | `LEATHER` / `LEATHER_EDGE` (auch `WOOD_LIGHT`) | `#40331f` / `#2f2618` |
| Linien, Marken, Ornamente | Altgold | `OLD_GOLD` (auch `GOLD`) | `#c9a45c` |
| Zahlen, Gewähltes, Titel | Goldlicht | `GOLD_LIGHT` (auch `FOCUS_TEXT`, `BRASS_LIGHT`) | `#ecd08f` |
| leise Linien, zweite Rahmenlinie | Goldschatten | `GOLD_SHADE` (auch `PANEL_BORDER`) | `#8f7340` |
| Außenlinie einer Tafel / leise Tafel | Rahmenlinie | `BRASS` / `BRASS_DARK` | `#b8975a` / `#7d6539` |
| Hauptaktion (Fläche), Schrift darauf | Blattgold | `LEAF_GOLD` / `LEAF_GOLD_EDGE`, `INK_ON_GOLD` | `#e0bf78` / `#bd974e`, `#2a1c08` |
| Text auf dunkel | Pergament hell | `PARCHMENT` | `#f1e6c8` |
| Nebentext auf dunkel | Leinen | `LINEN` (auch `PARCHMENT_DIM`) | `#c4b494` |
| Lesefläche (Mitte / Rand) | Pergament | `PARCH` / `PARCH_EDGE` | `#f3e9cd` / `#d8c594` |
| Text und Strich auf Pergament | Tusche | `TUSCHE` (auch `INK`) | `#2a1f14` |
| Nebentext auf Pergament | Sepia | `SEPIA` | `#4a3826` |
| Bestätigen | Moos | `MOSS` / `MOSS_EDGE`, Linie `MOSS_LINE` (auch `OK`) | `#4a5e32` / `#3a4a27`, `#a3b578` |
| Abbrechen, Gefahr | Siegellack | `LACQUER` / `LACQUER_EDGE`, Linie `LACQUER_LINE` (auch `WARN`) | `#923827` / `#72281c`, `#dc9a84` |
| „Du bekommst“ | Moosfeld | `MOSS_FIELD` (auch `TRAY_GET`) | `#38452c` |
| Gesperrt | Asche | `ASH`, Schrift `ASH_TEXT` (auch `TEXT_OFF`) | `#332d24`, `#b3a58a` |
| Auskunft, Wasser (Reserve) | Graublau | `GREY_BLUE` | `#6b8a92` |

Die Namen `WOOD…`, `BRASS…`, `PARCHMENT…` stammen aus dem früheren Stil und bleiben als Rollen im Code erhalten; neue Stellen nehmen die Namen der Tabelle.

- **Rot** (`RED`) heißt „fehlt“ oder „weniger“, **Grün** (`GREEN`) „Plus“ auf Pergament; auf dunkel stehen dafür `WARN` und `OK`. Dazu kommt immer ein Zeichen (Menge, Strich, Haken); Farbe allein trägt nie eine Auskunft.
- **Abdunkelung** (`SCRIM`, Mulde mit 78 % Deckkraft) hinter jeder Tafel, die über dem Spiel liegt; leichte Stufe `SCRIM_LIGHT` (58 %) für Tafeln, die man nur ansieht. Nie reines Schwarz.
- **Nicht verfügbar**: Bild mit `OFF_TINT` einfärben, Schrift `ASH_TEXT`; eine leere Münze steht mit 45 % Deckkraft, ihre Null in `#a09479`.
- **Volksfarben** bleiben wie in `data/balance.json` (Handelsliga `#E07A2E`, Bergvolk `#76132F`, Waldläufer `#FFAEC9`, Seefahrerbund `#2F62AE`). Sie stehen nur im Wappenschild; jedes Schild hat einen hellen Papierrand, damit auch Weinrot und Purpur auf dunklem Grund klar stehen. Für Linien und Namen auf dunkel gibt es aufgehellte Töne (`KtArt.PEOPLE_LIGHT`, `UITheme.people_text`).
- **Rohstoffe** (Münze hell / dunkel): Holz `#bfcc98` / `#93a66e`, Lehm `#c47f60` / `#99502f`, Wolle `#f4eeda` / `#d6ccb0`, Getreide `#ecc96a` / `#c99c38`, Erz `#b3c0c6` / `#84959d`. **Waren**: Bretter `#cdb07c`, Ziegel `#d58a66`, Tuch `#bccdd0`, Brot `#e6bb78`, Quader `#cfcabb` (`KtArt.COINS`).

### Kontrast (gemessen, WCAG; geprüft in `tests/run_tests.gd`)

| Paar | Verhältnis |
| --- | --- |
| Text auf Tafel / im Kopfband | 11,9 / 14,6 : 1 |
| Nebentext auf Tafel / im Feld / im Moosfeld | 7,3 / 6,4 / 5,0 : 1 |
| Goldzahl / Goldmarke auf Tafel | 9,9 / 6,3 : 1 |
| Hauptaktion: Tinte auf Blattgold / gedrückt | 6,1 / 5,0 : 1 |
| Bestätigen, Abbrechen, Neutral (alle Zustände) | mindestens 4,5 : 1 |
| Gesperrt | 5,6 : 1 |
| Tusche / Sepia auf Pergament (dunkelste Stelle) | 9,5 / 6,5 : 1 |

Alle Texte liegen bei mindestens 4,5 : 1.

### Farbschwäche

Holz und Lehm fallen bei Rot- und Grünschwäche in denselben Olivton. Deshalb ist Lehm deutlich dunkler als Holz, und jede Münze ist zuerst am Bild erkennbar, dann an der Helligkeit, zuletzt am Farbton. Rohstoffe sind rund, Waren eckig mit eingezogenen Ecken. Die Völker bleiben an der Form des Heroldsbilds erkennbar (Kreis, Dreieck, Raute, Quadrat, wie auf den Figuren).

### Named Rules
**Die Regel vom hellsten Gewählten.** Was gewählt ist, ist das Hellste im Bild: zweite Außenlinie in Goldlicht, Rauten, Schein.

**Die Regel vom knappen Gold.** Goldflächen gibt es nur für die eine Hauptaktion und den gewählten Reiter; sonst ist Gold Linie, Zahl oder Titel.

## Typography

| Einsatz | Schrift |
| --- | --- |
| Titel, Überschriften, Marken, Namen der Spieler und Völker, Reiter: nur Versalien, gesperrt | Cinzel, variabel, Gewicht 750 (`font_title`) |
| Fließtext, Knöpfe (fett, normale Schreibung), Zahlen (fett, Versal- und Tabellenziffern), Hinweise | Alegreya, variabel, Gewicht 560, fett 760 (`font_body`, `font_bold`) |
| Kartennotiz, z. B. „Ertrag“ | Alegreya kursiv (`font_italic`) |

Alle unter SIL OFL 1.1, Lizenzen in `assets/fonts/`. Cinzel hat ä ö ü ß, aber kein großes ẞ und keinen Pfeil: in Versalien wird ß zu SS („GRÖSSE“), Pfeile kommen aus dem Rückfall (Alegreya fett, Noto Sans Symbols 2) und stehen besser nie in Cinzel. Knöpfe stehen nicht in Versalien: lange deutsche Wörter („Seefahrerbund anbieten“) bleiben so lesbar und schmal. `UITheme.title_label` und `UITheme.label(…, "heading" | "subhead" | "mark")` setzen Versalien selbst.

### Hierarchy
- **Titel** (46, `FONT_SIZE_TITLE`, Goldlicht mit dunklem Schatten): Spielname, Kopf eines Menüs.
- **Display** (36, `FS_DISPLAY`): Titel eines großen Ereignisses, Eingabefeld für Namen.
- **Überschrift** (30, `FS_HEADING`): Kopf einer Tafel, Abdeckbild beim Zugwechsel.
- **Groß** (26, `FS_LEAD`, fett): Text auf Menüknöpfen, große Zahlen.
- **Zwischenüberschrift** (22, `FS_SUBHEAD`; Zahlen fett `FS_NUMBER`): Listenzeilen, Kopf einer Gruppe, Knöpfe normaler Höhe.
- **Text** (19, `FS_BODY`): Fließtext, Hinweise, Tastenhinweise, schmale Knöpfe.
- **Klein** (16, `FS_SMALL`): Nebentext, Beschriftungen, Marken in Cinzel, Protokoll. Kleinste Schrift im Spiel (`MIN_FONT`).

Selbst gezeichneter Fließtext (`_draw`) bekommt 3 Pixel Zeilenabstand über `UITheme.para` (`LINE_GAP`). Aufruf immer `UITheme.fs(UITheme.FS_…)`: Die Option „Schriftgröße“ wirkt darüber. Ausnahme ist Schrift, die in ein festes Feld eingepasst wird (`fit_text`, `fit_line`, Zahl im Siegel); sie darf zwischen den Stufen liegen, nie unter 16. Text auf Pergament steht in Tusche ohne Schatten.

### Named Rules
**Die Sofa-Regel.** Nichts steht unter 16 Punkt bei 720 Zeilen.

## Layout

- Bezugsgröße 1280 × 720; das Fenster skaliert. Geprüft wird in 1280 × 720 und 1920 × 1080, dazu Schrift 130 %.
- Breiter als 16:9 (21:9, 32:9): Die Spieloberfläche steht mittig in 16:9, mindestens 1280 breit (`UITheme.hud_inset`), die Insel in derselben Lage wie bei 16:9, links und rechts nur Meer. Ist die Oberfläche schmaler als 1280 (UI-Größe 110/125 %), werden Hand und Aktionsleiste gemeinsam verkleinert. Kleinstes Fenster 960 × 540. Geprüft in `layout_test` (`test_odd_screens`) und mit `tools/aufloesung_shots.tscn`.
- Abstände im Raster 4 · 6 · 8 · 12 · 16 · 24 (`GAP_XS` bis `GAP_XXL`): zwischen Zeilen 6, zwischen Teilen einer Zeile 8, zwischen den Teilen einer Tafel und zwischen Karten einer Reihe 12, zwischen Gruppen 16, zwischen Knöpfen einer Entscheidung 24. Feste Kompositionen im Spiel (Spielertafel, Leiste, Hand) sind auf den Pixel eingepasst und behalten ihre Maße.
- Listenzeilen sind 42 hoch (`ROW_H`), mit Bild 50 (`ROW_H_ICON`). Menüknöpfe 300 × 56.
- Spiel: Spielertafeln links oben (236 × 94), Protokoll rechts oben (256 breit), Hand unten links, Aktionsleiste unten rechts, Tastenhinweise darunter. Maße in `scripts/ui/hud.gd`.
- Am Zug: Die Tafel ist eingerückt, trägt die Doppellinie und einen Rahmen in Volksfarbe mit mindestens 3:1 auf der Tafel (`Hud._turn_frame`; dunkle Volksfarben werden dafür aufgehellt), der Name steht in Goldlicht. Der Rahmen am Zug ist immer deutlicher als die leise Linie der wartenden Tafeln.
- Schrift, die frei über dem Brett steht (Tastenzeile im Spiel), liegt auf einem weichen Verlauf in Tinte am unteren Bildrand (`UITheme.bottom_shade`, 64 hoch, unten 66 %), nie in einem Kasten.
- Menüs (Hauptmenü und Pause gleich, 23.12.2026): Listen und Sicherheitsfragen stehen links in derselben Spalte (`MenuList.SIDE_LEFT`/`SIDE_W`), rechts bleibt die Insel bzw. das Brett sichtbar (in der Pause leichtere Abdunkelung rechts); große Tafeln (Optionen, Regeln, Spielstände, Code-Eingabe) stehen mittig. Jede Menütafel ist `MenuList.dialog()` (480 breit, Zeilen mittig). Sicherheitsfragen: die sichere Wahl („Nein, …“) zuerst und gewählt. Fußzeile unten mit `KeyHints.fill_pairs` (Auswählen · Zurück), anklickbar; B, Esc und Rechtsklick gehen überall eine Seite zurück, auf der ersten Pausenseite heißt das „Weiter“. Seitenwechsel: nur Einblenden (`UITheme.fade_in`, T_STD). Auf der Hauptseite fragt Zurück „Spiel beenden?“ (Fußzeile „Beenden“); „Nein“ oder ein zweites Zurück führt auf den Knopf zurück, auf dem man stand.
- Was gerade nichts bewirkt, tritt zurück und wird beim Blättern übersprungen: freie Plätze unter „Spiel laden“ (Deckkraft 55 %, Links/Rechts und Maus gehen daran vorbei), Computer-Plätze bei „Wer spielt welches Volk?“ (Wappen `OFF_TINT`, Name matt). Die Fußzeile nennt nur Tasten, die auf dieser Seite etwas tun (Statistik ohne „Blättern“).
- Tabellen (Siegtafel, Statistik): Kopfzeile matt und klein, Zahlen mittig in festen Spalten. Die Zeile, um die es geht (Sieger), liegt auf einem Band wie eine Listenzeile (`row_box(false)`); eine Summenzeile trennt eine Linie in `BRASS_DARK`.
- Wechselnder Text steht in festen Zeilen (`fit_text`, `fixed_slot`, `reserve_lines`); etwas ausblenden heißt `modulate.a = 0`, nicht `visible = false`.

## Elevation & Depth

Zwei Ebenen: das Spiel und Tafeln darüber. Tiefe entsteht durch weiche, warm dunkle Schatten und die Abdunkelung, nie durch Unschärfe oder Glas.

- Schatten von Tafeln und Knöpfen: weich (etwa 5), 3 nach unten, warmes Dunkel mit 50 % (`KtBox.shadow_*`). Gedrückt: kein äußerer Schatten, dafür ein Schatten von oben nach innen. Gesperrt: kein Schatten.
- Gewählt: statt mehr Schatten ein weicher Schein in Goldlicht um die Fläche (34 %); unter der Maus derselbe Schein als Hauch (16 %).
- Prägung: Knöpfe und Plaketten tragen Licht von oben und einen dunkleren Fuß (siehe „Knopf“); kein Glanz, kein Verlauf über die ganze Fläche.
- Papier: feines Korn und wenige Flecken (`KtBox.grain`), auf Pergament schwächer; kein Glanz.
- Schrift auf dunkel: 1 Pixel Schatten nach unten.

## Shapes

| Merkmal | Wert |
| --- | --- |
| Rahmen | Doppellinie: außen 1,3 in Rahmenlinie oder Gold, innen im Abstand 5,3 eine 0,8-Linie in Goldschatten. Leise Flächen (Feld, wartende Tafel) haben nur eine Linie |
| Ecken | eingezogen (Viertelkreis nach innen): Knopf 6 (`R_M`), Feld 7 (`R_FIELD`), Tafel 11–13 (`R_L`), große Tafel 17 (`R_XL`); Marken 3 (`R_XS`), kleine Flächen 5 (`R_S`) |
| Karte | eingezogene Ecke mit Stufe (Radius 15, Stufe 6): Völkerkarte, Entwicklungskarte; auf Pergament 9 / 4 |
| Linien | früher 2 · 3 · 4 breite Ränder sind jetzt feine Linien 1,1 · 1,3 · 1,7 (`UITheme.line_width`); Betonung kommt aus Farbe und zweiter Linie, nicht aus Dicke |
| Wappenschild | Dreieckschild, Feld in Volksfarbe, heller Papierrand, Schraffur rechts unten, helles Heroldsbild in Form des Volkszeichens, darin das Wappenbild in Tusche (Waage, Schlägel und Eisen, Tanne, Anker). Unter 30 ohne Wappenbild (`KtArt.shield`) |
| Münze | Rohstoff rund, Ware eckig; Tuscherand, Innenring, Schraffur, Bild in Tusche. Unter 38 ohne Schraffur und Innenring, Strich kräftiger (`KtArt.coin`) |
| Siegel | Siegpunkte: dunkle Scheibe mit Goldring, Stern oben, Zahl in Goldlicht (`KtArt.seal`) |
| Symbole | Linien in einer Strichstärke (`KtArt.icon`), Farbe Altgold, in der Hauptaktion Tinte |
| Trenner | Linie mit Raute in der Mitte (`KtArt.divider`); Kopfornament mit zwei Schnörkeln über Titeln (`KtArt.head_ornament`); Windrose (`KtArt.compass`) |

Keine Nieten, keine dicken runden Ecken, keine schwarzen Konturen. Rund sind nur Porträts, Rohstoffmünzen, Siegel und Tastenbilder.

## Components

Vorlagen der Rahmen stehen in `UITheme.KT` und werden mit `UITheme.kt(name, zustand)` geholt: `tafel`, `still` (wartend), `aktiv` (am Zug), `feld`, `mulde`, `feldmoos`, `perg`, `pergfeld`, `karte`, `kartewahl`, `karteperg`, `plakette`, `neutral`, `haupt`, `ja`, `nein`, `reiteran`.

### Knopf (`UITheme.button_box`, Basisknopf `wood_button.gd`)
Vier Rollen: **Neutral** (Leder), **Hauptaktion** (Blattgold, Tintenschrift; je Tafel höchstens eine), **Bestätigen** (Moos), **Abbrechen/Gefahr** (Siegellack). Fünf Zustände, Lage und Größe immer gleich:

| Zustand | Was sich ändert |
| --- | --- |
| Normal | Fläche mit Doppellinie und Prägung |
| Maus darüber | Fläche 10 % heller, Linie heller, ein Hauch Schein in Goldlicht (16 %, `UITheme.HOVER_GLOW`) |
| Gewählt (Controller, Tastatur) | zweite Außenlinie in Goldlicht, je eine Raute links und rechts, weicher Schein. Die Linien liegen außerhalb der Fläche und brauchen 5 Abstand zum Nachbarn |
| Gedrückt | Fläche dunkler, Schatten von oben nach innen, äußerer Schatten fällt weg, die Prägung kehrt sich um (leises Licht an der Unterkante); hellt in 0,12 s auf. Die Schrift steht still |
| Gesperrt | Asche, flach (ohne Prägung), dazu ein Schloss vor dem Text (nie nur Farbe) |

Prägung (`KtBox.emboss`, in `UITheme.KT` als `praeg`): Licht von oben auf der oberen Hälfte der Fläche, dunklerer Fuß, eine helle Haarlinie unter der Oberkante und eine dunkle über der Unterkante. Knöpfe aller vier Rollen 1, gewählter Reiter 0,8, Plakette 0,55; Tafeln, Felder und Leseflächen bleiben flach. Sie liegt ganz in der Fläche und ändert weder Lage noch Größe.

Schrift: Alegreya fett in normaler Schreibung; Höhe 40 mit Text (19), 48 mit Zwischenüberschrift (22), Menüknopf 300 × 56 mit Groß (26). Fehlt noch eine Eingabe, ist die Hauptaktion kein Blattgold, sondern gesperrt und bleibt erreichbar: Ein Druck sagt, was fehlt.

### Code-Felder (`code_entry.gd`)
Ein Code fester Länge steht in einzelnen Feldern (44 × 50, Abstand 8, Gruppen durch einen Strich getrennt): getippt Pergament mit Tuscheschrift, leer ein Feld in Mulde, das nächste Feld mit Goldlinie. Kein Platzhalter-Text aus Strichen. Die Zeile hat feste Größe.

### Listenzeile (`UITheme.row_box`, `row_button_box`, Listen `menu_list.gd`, `options_list.gd`)
Feste Höhe, in Ruhe ein leises Feld (Leder 35 %, feine Linie), gewählt wie ein gewählter Knopf. Die Zeile, die eine Tafel abschließt („Weiter“), sieht auch ungewählt wie ein Knopf aus. Ein Wert zum Umschalten steht in einem Feld fester Breite (`value_cell.gd`): Pfeil links, Wert mittig, Pfeil rechts; nur das Pfeilpaar der gewählten Zeile ist hell.

### Tafel (`UITheme.menu_panel`, `frame_box`, `wood_panel`)
Nachtpapier mit Doppellinie und eingezogenen Ecken, weicher Schatten. Über dem Spiel immer mit Abdunkelung (`SCRIM`) dahinter. Am Zug (Spieler-Tafel, `Hud._tile_box`): Rahmen in der aufgehellten Volksfarbe mit Innenlinie, Name in Gold, dazu ein weicher Schein in der Rahmenfarbe um die Tafel (26 %, `Hud.TURN_GLOW`; außerhalb der Fläche, ohne Layout); wartende Tafeln haben nur eine leise Linie.

### Lesefläche (`UITheme.parchment_panel`, Vorlagen `perg`, `pergfeld`, `karteperg`)
Pergament mit Tuschelinien für alles, was gelesen wird: Protokoll, Diagramme der Siegtafel, Handelskarten. Text in Tusche, Nebentext in Sepia, ohne Schatten.

### Plakette (`UITheme.kt("plakette")`, klein `plaque_box`)
Dunkle Platte mit Rand in Goldlicht, Schild oder Symbol links, Versalien: Titel einer Tafel, „Spieler 1 ist am Zug“, „Zug 12“.

### Reiter
Bett in Mulde, der gewählte Reiter als Blattgold-Platte (`reiteran`) mit Tintenschrift, nicht wählbare matt mit Kreuz; Schultertasten links und rechts. Schrift Cinzel klein.

### Kopf- und Fußband (`UITheme.band`, `hud.gd`)
38 und 34 hoch (`HEAD_BAND_H`, `FOOT_BAND_H`; knapper als im Entwurf, damit die Spielertafeln bei UI 125 % über der Leiste bleiben), Tinte mit 90 % Deckkraft, zur Bildmitte hin eine goldene Haarlinie, 3 davor eine leise zweite Linie (Doppellinie wie an den Tafeln, `BAND_INNER_*`) und ein weicher Schatten von 7 aufs Spielbild (`BAND_SHADE_*`). Oben links Zug und wer am Zug ist (Schild, Name), mittig das Kopfornament (weicht einem langen Namen), rechts das Ziel und links davon die kleine Würfelanzeige; unten die Tastenhinweise. Das Ziel wächst nach links; das Ornament weicht auch ihm. Im Archipel steht dasselbe Band mit „Ziel: 3 Monumentstufen“, aber nur, wenn die Spielertafeln darunter noch über die Leiste passen (UI 125 % mit vier Spielern: kein Band, `a_base_hud._update_head`).

### Meldung (`event_ribbon.gd`)
Ereignisse, Hinweise und Titelwechsel erscheinen als Plakette: dunkle Platte mit Doppellinie und eingezogenen Ecken, Außenlinie in aufgehellter Volksfarbe oder Goldlicht, links eine dunkle Scheibe mit Goldring und Wappenschild oder Symbol, Titel in Cinzel. Kein Stoffband mehr.

### Tooltip (`UITheme.tooltip_box`, im Thema als `TooltipPanel` / `TooltipLabel`)
Name und Sperrgrund an Knöpfen, Münzen und Karten: kleine dunkle Platte mit einer Linie in Altgold, Schrift Klein (16) in Pergament hell. Ohne Schatten und Prägung, weil das Fenster des Tooltips alles außerhalb abschneidet.

### Kartenrand (`UITheme.vignette`)
Weiche dunkle Vignette in Tinte hinter der ganzen Oberfläche (30 % in den Ecken, Mitte klar); zusammen mit der leicht gedämpften Spielwelt (`docs/stil.md`) steht die Oberfläche ruhig vor dem Brett.

### Bilder als Dateien
Münzen und Wappenschilde liegen als SVG in `assets/icons` (`res_<rohstoff>.svg`, `res_<rohstoff>_klein.svg`, `ware_<ware>.svg`) und `assets/ui` (`schild_<volk>.svg`). Quelle der Zeichnung ist `scripts/ui/kt_art.gd`; `tools/kt_assets.gd` schreibt die Dateien neu. `Res.icon`, `Crest.texture` und `SymbolIcon` liefern sie an alle Stellen, auch an Hafenschilder und Ertrag auf dem Brett.

### Karte, Münze, Schild, Siegel (`game_card.gd`, `kt_art.gd`)
Siehe „Shapes“. Zähler: Münze, daneben die Zahl in Goldlicht (fett); 0 ist ausgegraut; eine Änderung lässt einen Goldring aufleuchten, die Größe bleibt.

### Tastenhinweise (`key_hints.gd`, `button_glyph.gd`)
Tastenbild passend zum Controller, daneben kurzer Text. Tastatur: Tastenkappe aus Pergament mit Tuscheschrift und dunklerer Unterkante. Gamepad: Raute aus vier Tasten nach Lage, die gemeinte in Goldlicht (stimmt für jedes Gamepad, auch quer gehaltene Joy-Cons; keine Herstellerlogos); Steuerkreuz mit hellen Armen. Standard: Bild 26 (`KEY_GLYPH`), Schrift Text (19). Auf Vollbild-Tafeln: Bild 30 (`KEY_GLYPH_LARGE`). In engen Tafeln im Spiel: Bild 22 (`KEY_GLYPH_SMALL`), Schrift Klein (16). Nie Tasten als Wort im Satz („A drücken“). Es steht immer nur eine Tastenzeile im Bild.

### Aktionsleiste: gewollter Unterschied
Klassisch Knöpfe mit Linien-Symbol (`action_bar.gd`), im Archipel Bildkacheln (`a_action_bar.gd`): gleiche Rahmen, anderer Inhalt. Das Bild einer Kachel liegt vertieft in der geprägten Kachel: weicher Schatten von seiner Oberkante nach innen (`UITheme.draw_inset_shade`), feine Tuschelinie darum, darunter eine Goldlinie als Kante zum Kostenstreifen. Erhabenes bedient man, Vertieftes sieht man an. Nicht angleichen, auch nicht in Maßen (Mattis, 20.12.2026).

## Motion

Drei Dauern für alles, was die Oberfläche selbst bewegt: 0,12 s (`T_FAST`: Druck, Loslassen, Aufblitzen), 0,2 s (`T_STD`: Ein- und Ausblenden, Seitenwechsel, Blättern), 0,45 s (`T_SLOW`: Bewegung über eine Strecke). Aufleuchten nach einer Änderung klingt 0,9 s ab (`T_FLASH`). Kurve: Quad, auslaufend; hin und zurück: Sinus, ein- und auslaufend. Tafeln öffnen nur mit Einblenden: Menüseiten und der Verlauf in `T_STD`, Fenster im Spiel (Handel, Karten, Abwurf, Rohstoffwahl) und die Volkskarte in `T_FAST` (`UITheme.fade_in`); löst ein Fenster ein anderes ab, steht es sofort da. Eingaben gelten vom ersten Bild an. Eigene Dauern haben nur Abläufe mit Dramaturgie (Stoffband, Klau-Minispiel, Werkbank, Siegtafel, Würfel). „Bewegung reduzieren“ blendet nur. Bewegt werden Farbe, Helligkeit und Deckkraft; Lage und Größe von Bedienflächen nie, auch die Schrift eines Knopfs steht still. Die eine betonte Bewegung ist der Zugwechsel: Die Plakette „… ist am Zug“ wird wie ein Stempel gesetzt. Punktgewinn und Zähler: Zahl wechselt, Goldring klingt aus, keine Größenänderung.

## Sound

Menütöne spielt `Audio` selbst zu jedem Eingabebefehl (`UI_SOUNDS`): Bewegen `ui_move` (leicht variiert), Bestätigen `ui_confirm`, Zurück `ui_back`, alle 6 dB leiser. Nicht erlaubt: `not_allowed`; abgelehnt im Handel: `trade_no`. Bildschirme rufen diese Töne nicht selbst auf, außer sie schalten `auto_ui` ab (Lobby: Beitritt `join`, Austritt `leave`, bereit `ready`, Start `start`).

## Do's and Don'ts

### Do:
- **Do** Farben, Größen, Ecken und Dauern aus `UITheme` nehmen; ein neuer Wert kommt zuerst dorthin.
- **Do** Rahmen über `UITheme.kt`, `frame_box`, `button_box` holen; nie eine eigene `StyleBoxFlat` mit runden Ecken für Tafeln und Knöpfe bauen.
- **Do** Schrift als `UITheme.fs(UITheme.FS_…)` setzen; Überschriften und Marken über `UITheme.label` (Versalien).
- **Do** für Fehlendes `RED` bzw. `WARN` nehmen und ein Zeichen dazu.
- **Do** Tafeln über dem Spiel mit `SCRIM` hinterlegen.
- **Do** Tastenhinweise mit `KeyHints` bauen.
- **Do** neue Bausteine für beide Spiele in `scripts/ui` anlegen.

### Don't:
- **Don't** Knöpfe, Zeilen oder Kacheln durch Fokus, Hover, Druck oder Text bewegen oder vergrößern; auch die Schrift nicht.
- **Don't** Schrift unter 16 setzen.
- **Don't** `Color("#…")` in einer Oberflächen-Datei schreiben, außer in gezeichneten Bildern (Symbole, Schilde, Münzen).
- **Don't** Gold als Fläche verwenden, außer für die eine Hauptaktion und den gewählten Reiter.
- **Don't** Pergament für Bedienflächen nehmen; es ist Lesefläche.
- **Don't** die klassische Aktionsleiste an die Bildkacheln des Archipels angleichen.
- **Don't** schwarze Konturen, Nieten, Glas, Unschärfe oder kühle Schatten einführen.
- **Don't** einen Stil-Schalter anbieten.
