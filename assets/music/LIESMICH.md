# Musik

Die Stücke erzeugt der Grafik-Worker (Designkonzept v2, Abschnitt 7). Das Audio-Autoload spielt sie über
den Bus „Musik“ (Lautstärke aus den Optionen) und blendet beim Wechsel 2 Sekunden über
(`Audio.set_music(anlass)`). Fehlt eine Datei, bleibt es still.

| Anlass | Datei (erste vorhandene zählt, .ogg/.mp3/.wav) | Wann |
| --- | --- | --- |
| `menu` | `1_aufbruch` | Hauptmenü |
| `lobby` | `7_hafenabend` (sonst Stück 1) | Lobby: ruhig, Laute und Harfe, 76 BPM |
| `game` | `2_erste_siedler` und `8_felder_im_wind` im Wechsel (je 2 Durchläufe) | Partie und Anleitung, Führender bis 4 Siegpunkte |
| `midgame` | `3_bluehende_insel` (sonst Stück 2) | Führender 5–7 Siegpunkte |
| `endgame` | `4_um_die_krone` | Führender ab 8 Siegpunkten |
| Einwurf | `5_sturm` (kein Loop) | bei einer gewürfelten 7, Musik wird solange leiser |
| `victory` | `6_sieg` | Siegbildschirm |

Loops: in der Importeinstellung der Datei „Loop“ aktivieren (außer `5_sturm`).

Stück 7 und 8 entstanden in der Nacht 17./18.12.2026 mit ElevenLabs Music v2.5 über Higgsfield (je ca. 17 Credits, `assets/credits_log.csv`), auf −16 LUFS gebracht wie die übrigen Stücke.
