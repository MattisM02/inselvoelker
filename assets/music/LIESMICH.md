# Musik

Die Stücke erzeugt der Grafik-Worker (Designkonzept v2, Abschnitt 7). Das Audio-Autoload spielt sie über
den Bus „Musikstuecke“ (sendet in „Musik“, Lautstärke aus den Optionen). Fehlt eine Datei, bleibt es still.

## Musiksystem (seit 22.12.2026, CR A-23: „stundenlang hörbar, abwechslungsreich“)

- Je Anlass eine Auswahl (`PLAYLIST` in `scripts/autoload/audio.gd`). Beim Betreten eines Anlasses kommt
  sein Erkennungsstück (erstes der Liste), danach zufällig, aber keines der zuletzt gespielten.
- Keine harten Schleifen: Jedes Stück wird 3 s eingeblendet, klingt die letzten 6 s aus, dann folgt eine
  ruhige Pause (nur Meer, Wind, Möwen): Menü/Lobby 12–30 s, Spiel 20–60 s, Mittelspiel 20–50 s,
  Endspiel 10–25 s, Sieg 15–30 s.
- Jeder Durchlauf leicht anders: Lautstärke −1,5 bis 0 dB, Wärme (Tiefpass 20/13/9 kHz) auf dem Stücke-Bus.
- Anlasswechsel: Läuft ein Stück, das auch zum neuen Anlass gehört, spielt es weiter. Spiel ↔ Mittelspiel
  unterbricht nie (das nächste Stück kommt aus der neuen Auswahl). Menü, Lobby, Spielstart, Endspiel und
  Sieg blenden in 4 s über.
- Lautheit: alle Stücke auf −16 LUFS (gemessen 22.12.: −15,9 bis −16,1 LUFS), daher kein Pegelsprung.
- Format (23.12.2026, Spielgröße): Ogg Vorbis Qualität 4 (ca. 128 kbit/s, 44,1 kHz Stereo), neu kodiert aus den
  160-kbit/s-Fassungen: Musik 31 → 24 MB, Lautheit danach unverändert (±0,1 LU, Spitze ±0,5 dB). Neue Stücke so
  kodieren: `ffmpeg -i quelle -c:a libvorbis -q:a 4 ziel.ogg`.

| Anlass | Stücke (Erkennungsstück zuerst) | Wann |
| --- | --- | --- |
| `menu` | `1_aufbruch`, `7_hafenabend`, `9_sternennacht_am_hafen` | Hauptmenü |
| `lobby` | `7_hafenabend`, `1_aufbruch`, `9_sternennacht_am_hafen` | Lobby |
| `game` | `2_erste_siedler`, `8_felder_im_wind`, `10_morgennebel`, `11_fischerboote` | Partie und Anleitung, Führender bis 4 Siegpunkte |
| `midgame` | `3_bluehende_insel`, `8_felder_im_wind`, `2_erste_siedler`, `12_markttag`, `13_regen_auf_dem_strohdach` | Führender 5–7 Siegpunkte |
| `endgame` | `4_um_die_krone`, `14_wettstreit_der_voelker` | Führender ab 8 Siegpunkten (Spannung kurz vor dem Sieg) |
| `victory` | `6_sieg`, danach die Lobby-Stücke | Siegbildschirm |
| Einwurf | `5_sturm` | bei einer gewürfelten 7, Musik wird solange leiser |

Neue Stücke: Datei hier ablegen, Namen in `PLAYLIST` beim passenden Anlass eintragen, auf −16 LUFS bringen.

Stück 7 und 8 entstanden in der Nacht 17./18.12.2026 mit ElevenLabs Music v2.5 über Higgsfield (je ca. 17 Credits, `assets/credits_log.csv`), auf −16 LUFS gebracht wie die übrigen Stücke.

## Herkunft der Stücke

| Datei | Entstanden | Modell | Credits | Freigabe |
| --- | --- | --- | --- | --- |
| `1_aufbruch` bis `6_sieg` | 16.12.2026 | ElevenLabs Music v2.5 (Higgsfield) | 1,2–21,8 | Freikarte Nacht |
| `7_hafenabend`, `8_felder_im_wind` | 17.12.2026 | ElevenLabs Music v2.5 (Higgsfield) | je ca. 17–20 | laut Koordinator |
| `9_sternennacht_am_hafen` (Harfe, Glockenspiel, Streicher) | 22.12.2026 | ElevenLabs Music v2.5 (Higgsfield) | 21,8 | Storyboard `crs_2212/musik`, OK „B“ von Mattis |
| `10_morgennebel` (Holzflöte, Harfe) | 22.12.2026 | ElevenLabs Music v2.5 (Higgsfield) | 21,8 | dto. |
| `11_fischerboote` (Laute, Fidel, Schellen) | 22.12.2026 | ElevenLabs Music v2.5 (Higgsfield) | 21,8 | dto. |
| `12_markttag` (Blockflöte, Drehleier, Rahmentrommel) | 22.12.2026 | ElevenLabs Music v2.5 (Higgsfield) | 21,8 | dto. |
| `13_regen_auf_dem_strohdach` (Laute, Cello) | 22.12.2026 | ElevenLabs Music v2.5 (Higgsfield) | 21,8 | dto. |
| `14_wettstreit_der_voelker` (Rahmentrommel, Cello, Horn) | 22.12.2026 | ElevenLabs Music v2.5 (Higgsfield) | 21,8 | dto. |

Alle Stücke instrumental, nutzbar im Rahmen des Higgsfield-Abos (kommerziell, Plus). Die Stücke 9–14 je 2:30,
auf −16 LUFS (−15,9 bis −16,0) gebracht, Spitzen höchstens −1,4 dBFS, 4 s Ausklang am Ende, OGG Vorbis q5.
