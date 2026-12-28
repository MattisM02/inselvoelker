# Inselvölker im Browser

Stand 24.12.2026. Befund und Plan: `entwuerfe/web_touch/plan.md` (Phase 1). Nichts ist veröffentlicht; alles wird nur lokal geprüft.

## Bauen und ansehen

- `sh tools/export_web.sh` schreibt nach `builds/web` (Vorgabe „Web“, ein Faden, Renderer Compatibility/WebGL 2).
- `sh tools/export_web.sh --vorrat` nimmt danach den Shader-Vorrat auf (siehe „Erster Start“); für alles, was Spieler zu sehen bekommen.
- Die Seite selbst ist `tools/web/shell.html` (Ladebild, Vorwärmen, Start des Spiels).
- Lokal nimmt die Seite Startargumente über die Adresse: `http://127.0.0.1:8377/?arg=--&arg=--qa-autoplay`.
- `python -m http.server 8377 --bind 127.0.0.1 --directory builds/web`, dann `http://127.0.0.1:8377/`.

## Was im Browser anders ist

Alles hängt an `scripts/platform/web_env.gd` (`WebEnv.is_web()`); unter Windows ist nichts davon aktiv. Tests schalten den Browser mit `WebEnv.force = 1` ein.

| Fall | Windows | Browser |
| --- | --- | --- |
| Hauptmenü | Optionen und Spiel beenden nebeneinander | kein „Spiel beenden“, Optionen in voller Breite; Zurück im Hauptmenü tut nichts |
| Pausemenü | mit „Spiel beenden“ | ohne (man schließt den Tab) |
| Online spielen | Hosten, Fortsetzen, Beitreten | Tafel mit der Meldung, dass Online im Browser noch nicht geht (kein UDP, keine Fäden) |
| Fenstermodus | Fenster, Vollbild, randlos; F11 | Fenster oder Vollbild; beim Start immer Fenster (Browser erlauben Vollbild nur nach Klick oder Taste); F11 gehört dem Browser |
| Esc im Vollbild | Zurück/Pause | Chrome/Edge: Esc kommt im Spiel an, langes Halten verlässt das Vollbild (Keyboard Lock). Andere Browser: Esc verlässt das Vollbild, die Optionen zeigen danach wieder „Fenster“ |
| Grafik-Optionen | mit Auflösung und VSync | ohne beide (bestimmt der Tab) |
| Tab im Hintergrund | Fokusverlust pausiert lokal | dasselbe, dazu Ton aus, solange der Tab verdeckt ist |
| Privates Fenster | – | Hinweis unten links im Hauptmenü: Spielstände gehen beim Schließen verloren (Erkennung nach bestem Wissen je Browser) |
| Safe-Area (Notch, Home-Indicator) | – | Spielbild liegt innerhalb, Rand dunkel. Godots Größenregel bleibt „Adaptive“; `tools/web/iv_start.js` meldet `innerWidth`/`innerHeight` ohne die Ränder, `iv_seite.css` rückt die Leinwand ein. Nie `canvasResizePolicy = 0` setzen (#548: Leinwand blieb 300×150, Seite weiß). Prüfen: `IV_PORT=<port> node tools/web_touch/ipad_probe.mjs <ordner> 844 390 3 0,47,21,47` (stellt die Ränder nach) |
| Hochformat | – | Tafel „Bitte Gerät drehen“ (am Rechner „Bitte Fenster breiter ziehen“), `scripts/ui/rotate_notice.gd`; im Vollbild hält das Handy das Querformat fest |
| Sonnenschatten | weich, lange Schatten | aus (`BoardView.WEB_SUN_SHADOWS`): Der Web-Renderer (Compatibility, Godot 4.8) rechnet mit beschatteter Sonne Umgebungslicht, Nebel und Flächennormalen falsch, das Bild wurde deutlich heller und blass; die Schatten selbst waren dort ohnehin kaum zu sehen. Gebäude stehen über die Kontaktschatten des Geländes weiter am Boden. Nach einem Engine-Fix die Konstante auf `true` stellen und neu messen |
| Vertexfarben (Felsmassive, Tiere) | roh | `prop_toon.gdshader`, `critter.gdshader`: im Web-Renderer zurückgewandelt (kommen dort schon linear an, sonst fast schwarze Berge) |
| Musik | im Paket | eigenes Paket `musik_<prüfsumme>.pck` neben `index.pck`, nach dem ersten Menübild nachgeladen (`scripts/platform/web_musik.gd`), erster Download gepackt 49,7 → 26,5 MB |

Farbabgleich Browser gegen Windows (W2, `tools/renderer_vergleich.tscn`, gleiche Szene und Kamera; mittlere Farbdifferenz ΔE in Lab, Helligkeit L, Sättigung in %, Bildmitte). Gemessen in Chrome (Testbau mit dieser Szene als Hauptszene) gegen Windows mit `--rendering-method mobile`:

| Bild | Chrome vorher ΔE / L / Sättigung | Chrome jetzt ΔE / L / Sättigung | Windows L / Sättigung |
| --- | --- | --- | --- |
| klassische Partie | 14,5 / 77,1 / 23,9 | 5,7 / 65,2 / 29,8 | 65,2 / 28,1 |
| klassische Partie nah | 14,4 / 78,5 / 25,5 | 6,8 / 67,3 / 32,7 | 67,7 / 29,6 |
| Archipel | 17,4 / 80,0 / 24,1 | 5,8 / 65,0 / 29,3 | 64,8 / 29,8 |
| Archipel nah | 16,0 / 81,9 / 24,4 | 3,7 / 67,4 / 30,8 | 67,2 / 30,8 |
| Hauptmenü (unter Windows mit `--rendering-method gl_compatibility`) | 13,1 / 57,3 / 30,3 | 7,2 / 48,2 / 34,3 | 49,0 / 32,7 |

Im Browser sieht das Hauptmenü anders aus (kein „Fortsetzen“, kein „Spiel beenden“), darum gilt dort der Vergleich im Compatibility-Renderer unter Windows. Bilder: `entwuerfe/web_touch2/w2/`.

Requisiten und Figuren (29.12.): Der Compatibility-Renderer gibt Shadern Texturen und `source_color`-Werte als sRGB statt linear und erwartet `ALBEDO` ebenso. Entsättigen und Aufhellen ergaben dort viel kräftigere Bäume und Öfen. Shader, die mit Farben rechnen, binden darum `farbraum.gdshaderinc` ein (`rein()` auf jede gelesene Farbe, `raus()` auf das Ergebnis). Gemessen unter Windows mit `gl_compatibility` gegen `mobile`, ΔE vorher / jetzt: klassisch 5,0 / 4,3, klassisch nah 6,7 / 4,9, Archipel 3,2 / 3,6, Archipel nah 3,8 / 3,5, Hauptmenü 9,6 / 7,7. In Chrome noch nicht nachgemessen.

Zwei Windows-Läufe derselben Szene weichen schon um ΔE ~2 voneinander ab (Wellen, Vögel, Würfel). Der Rest kommt von fehlenden Schatten und kleinen Unterschieden im Glow.

Spielstände, Optionen und Erfolge liegen im Speicher des Browsers (IndexedDB) und bleiben über Neuladen erhalten.

## Erster Start

Befund (Chrome, RTX 3080, erster Besuch mit leerem Shader-Speicher): Die Seite stand rund 40 s still, bevor das Menü erschien. 34–38 s davon wartete der Browser auf 105 Shader-Programme, die das Spiel im ersten Bild nacheinander verlangt (je rund 0,3 s, unter Windows übersetzt Chrome sie nach Direct3D).

Lösung ohne Eingriff in die Engine: Die Seite übersetzt dieselben Programme vorab und gleichzeitig (Browser-Erweiterung `KHR_parallel_shader_compile`, die Seite bleibt dabei bedienbar und zeigt den Fortschritt). Der Browser legt fertige Programme in seinem Speicher ab; verlangt das Spiel danach dasselbe Programm, bekommt es das fertige. Dafür müssen Quelltext, Attribut-Bindungen und eingeschaltete WebGL-Erweiterungen genau gleich sein, darum wird der Vorrat aus einem echten Lauf aufgenommen:

- `tools/web/start_messen.mjs --aufnehmen=…` hängt sich im Browser vor die WebGL-Aufrufe und schreibt alle Programme nach `builds/web/shader_vorrat.bin` (gzip, rund 2,4 MB für das Menü; mit Partie und Archipel mehr).
- `tools/export_web.sh --vorrat` nimmt Menü, eine ganze klassische Partie (Autoplay) und den Start einer Archipel-Partie auf.
- `shell.html` lädt die Datei neben dem Spiel, wärmt zuerst nur die Programme des Menüs vor (Feld `menue`) und startet das Spiel danach; den Rest (Partie, Archipel, Sieg) übersetzt die Seite in kleinen Portionen, während das Menü schon läuft. Fehlt die Datei, kann der Browser die Erweiterung nicht oder dauert es länger als 25 s, startet das Spiel wie bisher.

Grenzen: Der Vorrat passt zu genau diesem Export und zu Browsern, die dieselben Shader-Quelltexte bekommen (gemessen: Chrome unter Windows). Wo er nicht passt, kostet er nur Rechenzeit im Hintergrund, nie einen Fehler. Nach jeder Änderung an Material oder Shadern neu aufnehmen (der Export löscht einen alten Vorrat). Die CI baut ohne Vorrat (keine Grafikkarte).

Messen: `node tools/web/start_messen.mjs --sekunden=40` startet ein frisches Chrome-Profil (erster Besuch) und meldet Stillstände über 100 ms, die Zeit in den WebGL-Aufrufen und Fehler der Konsole; `--zweimal` misst danach den zweiten Besuch.

## CI

`.github/workflows/web.yml` exportiert das Spiel für den Browser und lässt dort in Chrome ohne Fenster eine ganze Partie laufen (Autoplay, „RELEASE_AUTOPLAY OK“). Der Lauf startet nachts, von Hand und bei Änderungen an der Seite, am Export oder an `web_env.gd`. Er ist kein Pflicht-Check für den Merge.

- Nichts wird veröffentlicht, und es gibt kein Artefakt mit Spieldateien: Der Build bleibt auf dem Läufer und verschwindet mit ihm.
- Die CI hat keine Grafikkarte: Chrome rechnet die Bilder selbst (kleines Bild 480×270), und es gibt keinen Shader-Vorrat (die Seite startet dann ohne Vorwärmen).
- Die Zusammenfassung des Laufs nennt die Größe des ersten Downloads (roh und gzip).
## Leistung am Handy

Gemessen mit `node tools/web/bild_messen.mjs` (Chrome, Rechenzeit des Spiels je Bild im Hauptfaden, Menü und laufende Partie; `--drossel=4` bremst den Prozessor auf etwa ein Mittelklasse-Handy):

| Fall | Rechenzeit je Bild (Median / 95 %) |
| --- | --- |
| PC 1280 × 720, Partie | 5,6 ms / 7,2 ms |
| Handy 844 × 390 ×3, Partie, Bremse 4× | 14,5 ms / 17,2 ms |
| Tablet 1180 × 820 ×2, Partie, Bremse 4× | 19 ms / 33 ms |
| Menü, Bremse 4× | 8–10 ms |

Der Prozessor reicht also auch gebremst für 50–60 Bilder je Sekunde am Handy und rund 45 am Tablet. Die Grafikkarte dieses Rechners sagt über ein Handy nichts aus; dafür gibt es eine feste Grenze:

- Mit Finger (Handy, Tablet) rechnet der Browser die 3D-Welt mit höchstens 1600 × 900 Bildpunkten (`WebEnv.cap_3d`, nie unter der halben Auflösung). Ein Handy meldet sonst 2532 × 1170 Bildpunkte, gut doppelt so viele. Texte und Tafeln bleiben scharf, sie liegen über der 3D-Welt. Am PC ändert sich nichts.
- Beim ersten Start mit Finger ist die Grafikstufe „Mittel“ (wie auf dem Steam Deck); in den Optionen änderbar.
- Texturen: Keine einzige Textur nutzt ein Grafikkarten-Format (alle verlustfrei oder als WebP im Paket), es gibt also kein Format, das einem Handy fehlen könnte. Die Einstellung „für Mobilgeräte“ im Export spielt deshalb keine Rolle.

Offen bis zum Test auf einem echten Handy (noch nicht freigegeben): Bildrate und Wärme der Grafikeinheit, Speicher beim Laden (32 MB Programm, 17 MB Daten, Musik kommt nach).
