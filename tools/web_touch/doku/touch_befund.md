# Touch-Befund (Browser, Handy/Tablet) – Stand 24.12.2026

Nur gemessen, nichts umgebaut. Messskript: `tools/web_touch/touch_mess.gd` (+ `.tscn`). Rohdaten: `messung/touch_mess.txt` (alle Ziele je Bildschirm und Größe), `messung/touch_klein.csv` (alle Ziele < 44 px). Bilder: `bilder/<bildschirm>_<b>x<h>.png` (Hauptmenü, Lobby, klassisch, Archipel, Handel × 6 Größen).

Methode: Das Skript rastert jeden Bildschirm alle 4 Canvas-px (Archipel 6) über den echten Zeigerweg ab (`InputRouter.pointer_moved` → `claim_pointer`, genau der Weg eines Mausklicks und eines per Touch emulierten Klicks). Ein Ziel = gleicher Klickbefehl + gleicher Auswahlzustand der UI. Größe in Geräte-px = CSS-px im Browser (dort gilt die 44-pt-Regel). Dazu echte `InputEventScreenTouch/ScreenDrag` über `Input.parse_input_event`. Grenzen: gemessen ±1 Probe-Schritt; ein paar Streifen-Artefakte (< 6 px, 33 Stück) sind aus den Zählungen entfernt; der Klau-Fächer ist nicht sauber erfasst (Zahlen gleichen dem Handel, Lage nicht sicher getroffen).

## Kurzfassung

- Tippen funktioniert heute schon überall, wo die Maus funktioniert: Godot macht aus Finger 0 einen Linksklick (`emulate_mouse_from_touch=true`, gemessen). Hauptmenü, Lobby-Beitritt, Aktionsleiste, Handel, Würfeln, Zugwechsel gehen per Tippen.
- Es gibt keinerlei Touch-Code (0 Treffer für ScreenTouch/ScreenDrag/MagnifyGesture/virtual_keyboard in `scripts/`). Zwei-Finger-Zoom und -Drehen fehlen ganz (gemessen: Zoom bleibt 1,00).
- Das eigentliche Problem ist die Größe: Bei Handy quer (844×390) ist der Maßstab 0,54. 299 von 370 Zielen sind < 44 px, Brett-Ecken im Mittel 26×22 px, Tastenzeile 13 px hoch, kleinste Schrift 8,1 px (Grundschrift 16 → 8,7 px).
- Hochformat bricht: Bei 390×844 Maßstab 0,305, Schrift 4,6 px, alles winzig, Hafenschilder und Würfel riesig über einer kleinen Insel. Empfehlung: Querformat erzwingen.
- Gefährlich: Ein Tippen aufs Brett baut sofort (gemessen: Phase 0→1 bei einem Tippen auf eine Ecke). Mit der Maus sieht man vorher die Vorschau beim Überfahren; mit dem Finger nicht.

## 1) Eingabe-Architektur

- Alle Eingaben laufen über das Autoload `scripts/autoload/input_router.gd`. Godots GUI-Fokus und Button-Signale werden nicht benutzt; jede Tafel hat `hover(pos)` und meldet per `claim_pointer` den Befehl (z. B. `scripts/ui/menu_list.gd:220`, `scripts/ui/action_bar.gd:361`, `scripts/ui/trade_panel.gd:1091`, `scripts/ui/key_hints.gd:87`).
- Maus = Gerät `KEYBOARD` (-1) (`input_router.gd:34`, `:435`). Klick: `_mouse_button` schickt erst `pointer_moved`, dann den Befehl (`:461–477`). Darum wirkt ein emulierter Touch-Klick ohne vorherige Bewegung: gemessen „Tippen auf ersten Knopf → Seite 'new'“, „Lobby: 0 → 1 Platz per Tippen“.
- Ziehen auf freier Fläche = Brett verschieben (`input_router.gd:478–480`, `:496`; `game_screen.gd:3293`, `a_screen.gd:2334`). Gemessen: Ein-Finger-Ziehen verschiebt das Brett (1280×720 und 844×390). Beginnt der Finger auf einem Ziel (Ecke, Kachel), wird nicht gezogen, sondern gewählt.
- Nur Finger 0 wird zur Maus. Finger 1 wird ignoriert; Spreizen ändert den Zoom nicht (gemessen), MagnifyGesture wird nicht ausgewertet (gemessen).
- „Hover bleibt kleben“: Nach dem Loslassen bleibt `mouse_pos` stehen und `mouse_active` wahr (kein `WM_MOUSE_EXIT` bei Touch), `refresh_pointer` (`input_router.gd:586–590`) markiert weiter die zuletzt getippte Stelle. Gemessen: Tippen auf die eigene Spielertafel öffnet die Volkskarte (`game_screen.gd:2771`), sie bleibt nach dem Loslassen offen und schließt erst beim nächsten Tippen daneben.
- Tooltips (`action_bar.gd:145/167`, `hud.gd:933/1128`, `res_coin.gd:36`) erscheinen per Touch nie. Inhalt der Aktionsleiste steht aber auch in der Hinweiszeile (`action_bar.gd:286`), die beim Tippen mitwechselt; Entwicklungskarten-Tooltip in der Spielerzeile fehlt per Touch.
- Rechtsklick = Zurück (`input_router.gd:470–486`) und im Handel „eine weniger“ (`trade_panel.gd:1118`): Per Touch gibt es keinen Rechtsklick. Zurück ist meist über den antippbaren Hinweis „B: zurück“/„Zurück“ erreichbar (z. B. `game_screen.gd:2058`), aber 13–17 px hoch. Im Handel geht „weniger“ über die linke Kartenhälfte (`on_minus`).
- Mausrad = Zoom (`game_screen.gd:3284`, `a_screen.gd:2326`), Verlauf blättern (`hud`), Optionen/Erfolge scrollen (`options_list.gd`, `achievements_view.gd`): per Touch nicht erreichbar. Zoom-Hinweis „Q/E Zoom“ ist absichtlich nicht anklickbar (`key_hints.gd:12`, NO_CLICK).
- Mittlere Taste (Ziehen, Doppelklick = Gesamtansicht, `input_router.gd:445`) und Rechtsziehen = Drehen (`game_screen.gd:3296`): per Touch nicht erreichbar.
- Nur-Tasten: V = Verlauf im Archipel (`a_screen.gd:2014`; Protokoll ist aber antippbar), F8/F9/C Debug (egal), Pos1 Gesamtansicht, Y halten für „Karten nur beim Halten zeigen“ (`game_screen.gd:1068`, kein antippbarer Y-Hinweis gefunden), K/I/Tab haben antippbare Hinweise („Volk“, „Anleitung“, „Pause“ – gemessen, 13 px hoch bei 844×390).

## 2) Brett

- Trefferradius: 0,4 Feldmaß für Ecken/Kanten, 0,85 für Felder (`board_view.gd:1277`). Kamera 62° (`board_view.gd:3468`).
- Gemessen (Median Breite × Höhe in Geräte-px, Gesamtansicht Standardbrett):

| Fenster | Ecke (Siedlung) | Ecke ganz herangezoomt | Feld (Sturm) |
| --- | --- | --- | --- |
| 1280×720 | 48×40 | 96×84 | 100×88 |
| 844×390 | 26×22 | 54×44 | 54×48 |
| 932×430 | 29×24 | – | – |
| 1180×820 | 55×48 | – | – |
| 820×1180 | 44×36 | – | – |
| 390×844 | 17×16 | – | – |

- Am Handy sind Ecken in der Gesamtansicht nicht sicher treffbar; erst ganz herangezoomt ist die Größe ausreichend – und Zoom gibt es per Touch nicht.
- Tippen baut sofort (gemessen), weil der Klick erst markiert und im selben Zug bestätigt (`game_screen.gd:3246–3255`, Archipel `a_screen.gd:2293–2300`).
- Kamera: Verschieben per Ein-Finger-Ziehen geht. Zoom (`board_view.gd:1165 zoom_at`), Drehen (`:1160 rotate_by`, ±30°) und Gesamtansicht (`:1183 reset_view`) gibt es als Funktionen, aber ohne Touch-Auslöser.

## 3) Treffflächen < 44 px (kürzere Seite)

Zählung über alle gemessenen Bildschirme (Hauptmenü, Neues Spiel, Optionen, Online hosten, Online beitreten mit Code, Lobby, Namenseingabe, Brett Siedlung/Straße/Sturm, klassische Partie mit Aktionsleiste, Handel, Entwicklungskarten, Angebot, Abwurf, Klau-Wahl, Pause, Siegtafel, Archipel, Werkbank):

| Fenster | Maßstab | Ziele | davon < 44 px | kleinste Schrift |
| --- | --- | --- | --- | --- |
| 1280×720 | 1,00 | 372 | 148 | 15 px |
| 844×390 (Handy quer) | 0,54 | 370 | 299 | 8,1 px |
| 932×430 (Handy quer) | 0,60 | 307 | 254 | 9,0 px |
| 390×844 (Handy hoch) | 0,31 | 307 | 293 | 4,6 px |
| 1180×820 (Tablet quer) | 0,92 | 308 | 113 | 13,8 px |
| 820×1180 (Tablet hoch) | 0,64 | 307 | 249 | 9,6 px |

Das Wesentliche (Handy quer 844×390, Breite × Höhe):
- Tastenzeile überall („Handeln“, „Zugende“, „Pause“, „Volk“, „Anleitung“, „Zurück“, „Völker-Infos“, „+ Computer“, „Verbinden/Einfügen/Löschen“): 36–90 × 13–17 px. Das sind die einzigen Touch-Wege für LT/RT/Start/K/F1/B.
- Menüzeilen (Hauptmenü-Knöpfe ok: 227×30; Neues Spiel, Optionen, Pause): 232–308 × 22–26 px; Wertpfeile ⯇ in Optionen/Neues Spiel 48×20.
- Lobby: Volk-Pfeile ⯇/⯈ 13–15 × 28 px, „i“ 15×15 px (Karte selbst 191×267 ok).
- Klassische Aktionsleiste: Kacheln 30–46 × 37 px („Zug beenden“ 390×58 ok).
- Handel: Rohstoffkarten (Plus/Minus) 35×61, Partnerkacheln 72×41, „Mit der Bank tauschen“ 128×22, „Zurück“ 61×22.
- Abwurf: Rohstoffzellen 28×50. Angebot: Annehmen/Ablehnen 35 px. Siegtafel-Knöpfe 28 px.
- Archipel: Bildkacheln 49×52 (knapp ok), Bauplätze/Zusatzknöpfe 20–29 px, „Abreißen“ 58×16.
- Bildschirmtastaturen: Code-Eingabe 40 Tasten 33×28 px (1280×720: 60×52); Namenseingabe 46 Tasten 24×22 px (1280×720: 32×40, also schon am PC < 44).
- Brett: siehe 2).
- Bei 1280×720 (z. B. großes Tablet/Laptop mit Touch) bleiben vor allem Tastenzeile (24–32 px hoch), Lobby-Pfeile (24 px breit), Wertpfeile (32–36 px), Namenstasten (32 px) und Brett-Ecken (40 px hoch) unter 44.

## 4) Hochformat

- Mit `stretch canvas_items/expand` und Basis 1280×720 wird der Canvas bei 390×844 1280×2770 groß, Maßstab 0,305. Ergebnis (Bilder `*_390x844.png`, `*_820x1180.png`): Inhalte sind schmale Querformat-Layouts oben/unten, dazwischen leer; Schrift 4,6 px; Lobby-Karten werden lange Säulen; Hafenschilder skalieren mit der Bildhöhe (`board_view.gd:3687 sign_pixels(... view.y)`) und verdecken die Insel; im Archipel liegen die Würfel riesig über der Heimatinsel.
- TextFit meldet nichts Abgeschnittenes (0 bei allen Größen): Es bricht nichts weg, es ist nur unbenutzbar klein bzw. falsch gewichtet.
- Empfehlung: Querformat erzwingen. Im Browser gibt es keine sichere Sperre (Screen Orientation API nur im Vollbild/als PWA, iOS Safari gar nicht), deshalb: bei Höhe > Breite eine Tafel „Bitte Gerät drehen“ über das Spiel legen und die Partie pausieren (Aufwand S). Echtes Hochformat-Layout (HUD, Aktionsleiste, Lobby, Handel, alle Tafeln neu anordnen, Kamera/Schilder) wäre L+ und bringt bei einem Brettspiel für mehrere am Tisch wenig.
- Tablet hoch (820×1180) bleibt mit Maßstab 0,64 lesbarer als Handy quer, wird aber vom „Drehen“-Hinweis ebenfalls erfasst (Entscheidung offen, s. u.).

## 5) Texteingabe

- Es gibt keine LineEdit/TextEdit im Spiel (0 Treffer). Name und Einladungscode haben eigene Bildschirmtastaturen (`scripts/ui/name_entry.gd`, `scripts/ui/code_entry.gd`), antippbar (gemessen 40 bzw. 46 Tasten). Die Handy-Tastatur des Browsers öffnet sich also nie – das ist hier gut, die Spieltastatur reicht, nur die Tasten sind zu klein (s. 3).
- `html/experimental_virtual_keyboard=true` im Web-Export (`export_presets.cfg`) wirkt nur für LineEdit/TextEdit, also aktuell gar nicht.
- Echte Tasten liest `_input` (`code_entry.gd:326`, `name_entry.gd:381`); per Touch irrelevant, weil die Spieltasten alles abdecken.
- Lücke: „Einfügen“ (`code_entry.gd:283–284`) liest `DisplayServer.clipboard_get()`. Im Browser liefert das nur Godots eigene Zwischenablage, nicht den Code aus WhatsApp o. Ä. Ein geteilter Code muss am Handy abgetippt werden. Besser: Einladungslink mit Code in der Adresse (`?code=K7P2QX`), den das Spiel beim Start liest (Aufwand S–M, gehört zu T5).

## 6) Tastenzeile und Geräteart

- Tastenbilder kommen aus `scripts/ui/controller_type.gd` (Geräteart je Gerät, `detect` Zeile 101; „keyboard“ für -1), `scripts/ui/key_hints.gd` (Zeile, Klick über `hover`), `scripts/ui/button_glyph.gd`. Touch ist für das Spiel „keyboard“: Man sieht „Enter“, „H“, „N“, „Esc“, „Q/E“, „K“, „F1“ (siehe `bilder/klassisch_844x390.png`, `archipel_820x1180.png`).
- Eine Geräteart „touch“ müsste: keine Tastenkappen zeigen, die Zeile als echte Knöpfe (≥ 44 px) mit Text/Symbol bauen, unklickbare Hinweise (Steuerkreuz „Aktion wählen“, „Zoom“) weglassen oder durch Knöpfe ersetzen (Zoom +/−, Gesamtansicht), und Texte wie „A drücken“/„Beliebige Taste drücken“ als „Tippen“ formulieren (`ControllerType.hint_text`, Lobby-Platzhalter).
- Nur per Taste ohne Knopf: Zoom (LB/RB, Rad), Gesamtansicht (LB halten, Pos1), Drehen, Y halten (Karten nur beim Halten), V (Archipel, aber Protokoll antippbar). Alles andere hat einen antippbaren Weg.

## 7) Lobby, Zugwechsel, Würfeln, Halten

- Lobby-Beitritt per Tippen: geht (gemessen 0 → 1 Platz; `lobby.gd:1046–1047`). Alle Touch-Spieler sind dasselbe Gerät (-1): mehrere Menschen an einem Handy = „zu zweit an einem Controller“ (`lobby.gd:1107`), vorhandene Logik.
- Zugwechsel „A drücken“: Tippen irgendwo bestätigt (`game_screen.gd:3224–3227`), Text sagt aber „A“/„Enter“.
- Würfeln: Tippen irgendwo würfelt (`game_screen.gd:3224`; Archipel `a_screen.gd:2262`). Schütteln nur mit Controller-Bewegungssensor (`dice_hand.gd`); Handy-Beschleunigungssensor wird nicht genutzt (Bonus, nicht nötig).
- Halten: „Abreißen“ im Archipel wird gehalten (`a_explain.gd:26`, HOLD 0,9 s) – geht mit dem Finger (Maushalten), Knopf 58×16 px. „Karten nur beim Halten zeigen“: kein antippbarer Weg gefunden.
- Gebäudekarte im Archipel öffnet nur per Taste I/F1 bzw. Controller (`a_explain.gd:3`); per Touch über den Hinweis „Anleitung/F1“ (13 px) nach vorherigem Tippen aufs Gebäude.

## Funktionen: per Finger heute

| Funktion | per Finger heute | was fehlt | Aufwand |
| --- | --- | --- | --- |
| Menüs, Optionen, Pause wählen | ja (Tippen = Klick) | Zeilen 22–26 px hoch am Handy; Scrollen in Optionen nur Rad | M |
| Zurück (B/Rechtsklick) | über Hinweis „Zurück“ (13–17 px) | großer Zurück-Knopf in Touch-Art | S |
| Lobby beitreten | ja (gemessen) | Text „Beliebige Taste drücken“ | S |
| Volk wählen / Infos | ja, Pfeile 13×28, „i“ 15×15 | größere Pfeile, Wischen | S |
| Siegziel LT/RT | Mauspfeile vorhanden | Größe | S |
| Würfeln | ja (Tippen irgendwo) | Text „A/Enter“ | S |
| Zugwechsel bestätigen | ja (Tippen irgendwo) | Text | S |
| Aktionsleiste, Zug beenden | ja | Kacheln 30–46 px | M (in T3) |
| Brett: Ecke/Kante/Feld wählen | ja, aber sofort gebaut, Ecken 26×22 px | Tippen = markieren, zweites Tippen/Knopf = bauen; größerer Radius | M |
| Brett verschieben | ja (ein Finger, freie Fläche) | – | – |
| Zoom | nein | Zwei-Finger-Zoom, +/−-Knöpfe | M |
| Drehen | nein | Zwei-Finger-Drehen (optional) | S (mit Zoom) |
| Gesamtansicht | nein | Doppeltippen oder Knopf | S |
| Handel | ja (Karten, Partner, Knöpfe) | Größe; „weniger“ nur linke Kartenhälfte | M (in T3) |
| Angebot annehmen/ablehnen | ja, 35 px | Größe | S |
| Abwurf bei 7 | ja, Zellen 28×50 | Größe | S |
| Sturm versetzen | ja, Felder 54×48 | sofortiges Setzen (wie Ecken) | in T2 |
| Klau: Gegner/Karte wählen | Gegnerwahl ja (28 px); Fächer nicht sauber gemessen | prüfen | S |
| Entwicklungskarten | ja, ≥ 54 px | – | – |
| Volkskarte (K) | ja über eigene Tafel oder Hinweis „Volk“; bleibt offen | Schließen klar machen | S |
| Archipel: Kacheln, Werkbank | ja, Kacheln 49×52 | Bauplätze 20–29 px | M (in T3) |
| Archipel: Gebäudekarte, Abreißen | nur über 13-px-Hinweis „Anleitung“, Halten geht | Tippen-und-Halten aufs Gebäude | S |
| Verlauf | ja (Protokoll antippen) | Blättern nur Rad/Taste | S |
| Tooltips | nein | nötig nur für Entwicklungskarten-Namen | S |
| Karten nur beim Halten zeigen (Y) | nein | Halte-Knopf oder Option bei Touch ausblenden | S |
| Name eingeben | ja, Tasten 24×22 | Größe; Systemtastatur nicht nötig | S |
| Code eingeben | ja, Tasten 33×28 | Größe; Einfügen geht im Browser nicht | S–M |
| Pause öffnen | über Hinweis „Pause“ (13 px) | eigener Pause-Knopf | S |
| Hochformat | unbenutzbar | „Gerät drehen“-Tafel | S |

## Umbau-Pakete (Reihenfolge)

Grundsatz für alle: Touch nur aktiv, wenn ein Touch-Ereignis kam (`InputEventScreenTouch`) bzw. im Web auf Touch-Geräten; ein Controller- oder Tastendruck schaltet zurück. Windows-/Controller-Version bleibt so unverändert.

1. **T1 Geräteart „touch“ + Tastenzeile** (M). `input_router.gd` erkennt Touch selbst (statt nur Emulation), meldet `last_kind = "touch"`, Hover-Nachführung bei Touch aus (kein Klebe-Hover). `controller_type.gd`, `key_hints.gd`, `button_glyph.gd`: Art „touch“ ohne Tastenkappen, Hinweise als große Knöpfe, unklickbare weg; Texte „Tippen“ statt „A drücken“ (`ControllerType.hint_text`, Lobby, Abdeckbild). Risiko Windows/Controller: gering, wenn „touch“ nur durch echte Touch-Ereignisse gesetzt wird; Tastenzeilen-Tests (`tests/layout_test.gd`) müssen mitlaufen.
2. **T2 Brett-Gesten** (M). `input_router.gd`: Finger verfolgen, Zwei-Finger-Zoom (→ `board_view.gd zoom_at`), Drehen (→ `rotate_by`), Doppeltippen = Gesamtansicht (`reset_view`); Tippen aufs Brett nur markieren, Bestätigen per zweitem Tippen oder „Bauen“-Knopf (`game_screen.gd:3246`, `a_screen.gd:2293`, `:2306`); bei Touch größerer Trefferradius (`board_view.gd:1277`). Risiko: mittel für die Maus, wenn die Zwei-Schritt-Bestätigung versehentlich auch für Maus gilt – nur bei Art „touch“ schalten.
3. **T3 Mindestgrößen/Skalierung fürs Handy** (L). Bei kleinem Fenster (kürzere Seite < ~600 CSS-px) Basisauflösung kleiner wählen (z. B. 960×540 statt 1280×720 → Maßstab 0,72 statt 0,54) bzw. `content_scale_factor` anheben, und dann Tafeln prüfen, die bei 960×540 nicht passen (heute Mindestfenster `settings.gd:342`). Zusätzlich gezielt vergrößern: Tastenzeile, Lobby-Pfeile, Wertpfeile, Aktionskacheln, Handel, Tastaturen. Betroffen: `ui_theme.gd` (Größen), `hud.gd`, `action_bar.gd`, `lobby.gd`, `trade_panel.gd`, `name_entry.gd`, `code_entry.gd`, `options_list.gd`, `menu_list.gd`, `a_action_bar.gd`, `a_hud.gd`. Risiko: mittel – wenn nur an Touch/Kleinbild gekoppelt, bleibt 1280×720/Switch-Handheld gleich; Layout-Tests und `tools/aufloesung_shots.gd` als Kontrolle.
4. **T4 Hoch-/Querformat** (S). Tafel „Bitte Gerät drehen“ bei Höhe > Breite (nur Web), Partie pausiert wie bei Fokusverlust (`input_router.gd focus_changed`). Optional PWA mit `orientation: landscape`. Risiko: keins für Windows (nur Web).
5. **T5 Texteingabe** (S–M). Tastengrößen in Name/Code (in T3), Einladungslink mit Code in der Adresse statt Einfügen (`code_entry.gd`, `main.gd`/Online-Start, `JavaScriptBridge` nur im Web). Risiko: keins für Windows.

Nebenbefund außerhalb Touch: Web-Export hat `vram_texture_compression/for_mobile=false` (`export_presets.cfg`); Handys können die Desktop-Texturformate oft nicht – vor jedem Handy-Test prüfen (Leitung web_touch).

## Offene Entscheidungen für Mattis

1. Hochformat: Hinweis „Gerät drehen“ statt eigenem Hochformat-Layout? Empfehlung: ja, Hinweis (S statt L+).
2. Gilt der Hinweis auch für Tablets hochkant? Empfehlung: ja, gleiche Regel für alle (Tablet hoch ist mit Maßstab 0,64 auch zu klein).
3. Brett per Finger: Tippen markiert, zweites Tippen baut (statt sofort)? Empfehlung: ja, nur bei Touch; Maus und Controller bleiben wie heute.
4. Handy-Darstellung: Bei kleinen Bildschirmen alles größer (weniger Platz fürs Brett) statt 1:1 verkleinert? Empfehlung: ja, gekoppelt an kleine Fenster, sonst sind 80 % der Ziele zu klein.
5. Zwei-Finger-Drehen zusätzlich zu Zoom? Empfehlung: ja, kostet fast nichts extra.
6. Schütteln zum Würfeln mit dem Handy-Sensor? Empfehlung: nein, Tippen reicht.
7. Option „Karten nur beim Halten zeigen“ bei Touch: Halte-Knopf bauen oder Option dort ausblenden? Empfehlung: ausblenden (ein Handy sieht ohnehin nur, wer es hält).
8. Einladungslink mit Code in der Adresse für Online am Handy? Empfehlung: ja.
