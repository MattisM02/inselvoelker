# Musik

Die Stücke erzeugt der Grafik-Worker (Designkonzept v2, Abschnitt 7). Das Audio-Autoload spielt sie über
den Bus „Musik“ (Lautstärke aus den Optionen) und blendet beim Wechsel 2 Sekunden über
(`Audio.set_music(anlass)`). Fehlt eine Datei, bleibt es still.

| Anlass | Datei (erste vorhandene zählt, .ogg/.mp3/.wav) | Wann |
| --- | --- | --- |
| `menu` | `1_aufbruch` | Hauptmenü und Lobby |
| `game` | `2_erste_siedler` | Partie und Anleitung, Führender bis 4 Siegpunkte |
| `midgame` | `3_bluehende_insel` (sonst Stück 2) | Führender 5–7 Siegpunkte |
| `endgame` | `4_um_die_krone` | Führender ab 8 Siegpunkten |
| Einwurf | `5_sturm` (kein Loop) | bei einer gewürfelten 7, Musik wird solange leiser |
| `victory` | `6_sieg` | Siegbildschirm |

Loops: in der Importeinstellung der Datei „Loop“ aktivieren (außer `5_sturm`).
