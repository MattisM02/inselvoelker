# Steam-Store-Grafiken

Erzeugt mit `python tools/make_store.py` (Pillow). Godot ignoriert den Ordner (`.gdignore`).

| Datei | Größe | Steam-Feld |
| --- | --- | --- |
| `de/` bzw. `en/header_capsule_920x430.png` | 920x430 | Header Capsule |
| `…/small_capsule_462x174.png` | 462x174 | Small Capsule |
| `…/main_capsule_1232x706.png` | 1232x706 | Main Capsule |
| `…/vertical_capsule_748x896.png` | 748x896 | Vertical Capsule (zweizeiliges Logo) |
| `…/library_capsule_600x900.png` | 600x900 | Library Capsule |
| `…/library_logo_1280x720.png` | 1280x720, transparent | Library Logo |
| `library_hero_3840x1240.png` | 3840x1240 | Library Hero (ohne Schrift, wie Steam verlangt) |
| `page_background_1438x810.png` | 1438x810 | Page Background (ruhig, weichgezeichnet) |
| `logo_inselvoelker.png`, `logo_island_peoples.png` | 2400 breit, transparent | Logo deutsch/englisch |
| `screenshots/01…08` | 1920x1080 | Store-Screenshots aus dem echten Spiel |
| `kontaktbogen.png` | | Übersicht aller Grafiken |

- **Logo:** Titelschrift des Spiels (`assets/fonts/InselTitel-Bold.ttf`, OFL) als helles Holzschild mit brauner
  Seitenfläche und weichem Schatten, keine schwarze Kontur; darunter 5 Sechsecke in den Rohstofffarben.
- **Schlüsselbilder** (`quelle/keyart_*.jpg`): Higgsfield Nano Banana 3 (4K, 2 Credits je Bild) mit zwei echten
  Brett-Screenshots (Hafen, Nahansicht) als Stilvorlage; je Format 2 Varianten, Kosten in `assets/credits_log.csv`.
- **Screenshots:** `tools/stil_shots.tscn` (01), `tools/ui_shots.tscn` (02, 05–08), `tools/fx_shots.tscn` (03, 04),
  jeweils mit `--resolution 1920x1080`.

## Erfolgssymbole (achievements/)

22 Steam-Erfolge, je `<API-Name>.png` (farbig) und `<API-Name>_locked.png` (grau, gesperrt), 256 × 256 PNG.
Gleicher Holzrahmen und gleiches Licht für alle; Motive in `achievements/quelle/` (Higgsfield, nano_banana_3).
Übersicht: `achievements/kontaktbogen.png`. Neu bauen (auch App-Symbol `icon.png` und
`assets/icon/inselvoelker.ico`): `python tools/make_achievements.py`.
