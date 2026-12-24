# Aufbau-Trailer

Kurzer Trailer (rund 83 s, 1080p, 30 Bilder/s) für den Modus „Aufbau“. Alles aus der Engine aufgenommen und mit
ffmpeg geschnitten: keine Higgsfield-Credits, keine KI-Bilder. Die Werkzeuge hier ändern keine Spieldatei.

| Datei | Inhalt |
| --- | --- |
| `trailer.gd`, `trailer.tscn` | eine Einstellung je Aufruf: Szene, Kamerafahrt, Licht, Schlusstitel |
| `schnitt.py` | nimmt alle Einstellungen auf, legt die Schnitte auf den Takt, mischt die Musik |
| `probe.sh` | Standbilder einer Einstellung zum Prüfen |

## Bauen

```sh
python tools/aufbau_trailer/schnitt.py                 # alles aufnehmen und schneiden
python tools/aufbau_trailer/schnitt.py --neu=bau,abend # nur diese Einstellungen neu aufnehmen
python tools/aufbau_trailer/schnitt.py --nur-schnitt   # nur neu schneiden
sh tools/aufbau_trailer/probe.sh marsch 5.0 1.0,4.0    # Standbilder bei 1,0 s und 4,0 s
```

Ergebnis: `../entwuerfe/aufbau_neu/trailer/trailer.mp4` und `trailer_stumm.mp4` (der Ordner `entwuerfe` liegt neben
dem Repo). Braucht Godot, ffmpeg und einen Bildschirm; die Fenster öffnen sich auf Bildschirm 1 (Dell), ohne Ton.
Die Einzelbilder schreibt `trailer.gd` selbst (`--film=<ordner>`), weil der Movie Writer nur in Projektgröße
1280 × 720 aufnimmt.

## Ablauf

| Teil | Musik (assets/music) | Einstellungen | Herkunft |
| --- | --- | --- | --- |
| Morgen | `10_morgennebel` (76 Schläge/min) | `morgen`, `biome_a`, `biome_b` | echtes Spiel (`scripts/dorf`) |
| | | `herde` | Bibliotheken (Biome, Figuren) |
| Arbeit und Dorf | `12_markttag` (99,4) | `axt`, `hacke`, `sichel`, `spaten`, `bau` | Bibliotheken (Biome, Figuren, Gebäude) |
| | | `dorf_1`, `dorf_2`, `dorf_3`, `abend` | echtes Spiel |
| Wehr und Völker | `14_wettstreit_der_voelker` (95,8) | `wehr`, `finale` | echtes Spiel |
| | | `marsch`, `wz_handelsliga` … `wz_seefahrerbund` | Bibliotheken (Gebäude, Figuren, Biome) |

Jeder Schnitt liegt auf einem Taktanfang des laufenden Stücks (Tempo und erster Schlag in `schnitt.py`, gemessen an
den Einsätzen). Zwischen den drei Teilen blendet das Bild weich, innerhalb wird hart geschnitten.

Die Einstellungen aus dem echten Spiel starten `d_screen.gd` wie `tools/dorf_shots.gd`, spielen ein festes Drehbuch
vor (Startwert 7, Bergvolk) und führen die Kamera selbst. Morgen, Abend und Dämmerung sind Lichtstimmungen des
Trailers (`LICHT` in `trailer.gd`); im Spiel gibt es noch keinen Tag-Nacht-Wechsel. Wahrzeichen, Palisade und
Wachturm stehen bisher nur in der Gebäude-Bibliothek.

Eine neue Einstellung: Funktion in `trailer.gd`, Zeile im `match` von `_starte()`, Eintrag in `TEILE` in `schnitt.py`
(Name, Länge in Takten).
