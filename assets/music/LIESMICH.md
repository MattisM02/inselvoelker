# Musik

Die Stücke erzeugt der Grafik-Worker (Designkonzept v2, Abschnitt 7). Das Audio-Autoload spielt sie über
den Bus „Musik“ und blendet beim Wechsel 2 Sekunden über (`Audio.set_music(anlass)`). Fehlt eine Datei,
bleibt es still.

| Anlass | Dateiname (erste vorhandene zählt, .ogg/.mp3/.wav) | Wann |
| --- | --- | --- |
| `menu` | `menu`, `aufbruch` | Hauptmenü und Lobby |
| `game` | `game`, `erste_siedler`, `bluehende_insel` | Partie und Anleitung |
| `endgame` | `endgame`, `um_die_krone` | Führender hat mindestens 8 Siegpunkte |
| `victory` | `victory`, `sieg` | Siegbildschirm |

Loops: beim Import „Loop“ aktivieren (Godot-Importeinstellung der Datei).
