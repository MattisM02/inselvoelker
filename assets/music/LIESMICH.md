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

| Anlass | Stücke (Erkennungsstück zuerst) | Wann |
| --- | --- | --- |
| `menu` | `1_aufbruch`, `7_hafenabend` | Hauptmenü |
| `lobby` | `7_hafenabend`, `1_aufbruch` | Lobby |
| `game` | `2_erste_siedler`, `8_felder_im_wind` | Partie und Anleitung, Führender bis 4 Siegpunkte |
| `midgame` | `3_bluehende_insel`, `8_felder_im_wind`, `2_erste_siedler` | Führender 5–7 Siegpunkte |
| `endgame` | `4_um_die_krone` | Führender ab 8 Siegpunkten (Spannung kurz vor dem Sieg) |
| `victory` | `6_sieg`, danach die Lobby-Stücke | Siegbildschirm |
| Einwurf | `5_sturm` | bei einer gewürfelten 7, Musik wird solange leiser |

Neue Stücke: Datei hier ablegen, Namen in `PLAYLIST` beim passenden Anlass eintragen, auf −16 LUFS bringen.
Geplante Stücke (noch nicht erzeugt, warten auf OK): `entwuerfe/crs_2212/musik/storyboard.png`.

Stück 7 und 8 entstanden in der Nacht 17./18.12.2026 mit ElevenLabs Music v2.5 über Higgsfield (je ca. 17 Credits, `assets/credits_log.csv`), auf −16 LUFS gebracht wie die übrigen Stücke.
