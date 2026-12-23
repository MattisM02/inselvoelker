# Soundeffekte: Quellen und Lizenzen

Die Dateien der ersten Tabelle stammen von Kenney (https://kenney.nl), Lizenz **CC0 1.0 Universal** (gemeinfrei,
https://creativecommons.org/publicdomain/zero/1.0/). Eine Namensnennung ist nicht nötig, wir nennen
die Quelle trotzdem. Die Lizenz steht in der License.txt jedes Pakets und wurde am 15.12.2026 geprüft, für die Menütöne und Würfeltöne erneut am 16.12.2026.

Pakete:
- casino-audio: https://kenney.nl/assets/casino-audio
- music-jingles: https://kenney.nl/assets/music-jingles

| Datei | Paket | Originaldatei (Ordner Audio/) |
|---|---|---|
| `dice.ogg` | Kenney casino-audio | `dice-throw-2.ogg` (erster Aufprall beider Würfel auf Holz, ab 16.12.2026) |
| `dice_shake.ogg` | Kenney casino-audio | `dice-grab-1.ogg` (Klappern in der Hand beim Wurf) |
| `dice_roll.ogg` | Kenney casino-audio | `die-throw-4.ogg` (zweiter Aufprall, Rollen) |
| `dice_settle.ogg` | Kenney casino-audio | `die-throw-1.ogg` (dritter Aufprall, Ausrollen) |
| `start.ogg` | Kenney music-jingles | `Pizzicato jingles/jingles_PIZZI03.ogg` (Partie starten) |
| `win.ogg` | Kenney music-jingles | `Pizzicato jingles/jingles_PIZZI00.ogg` |

## Higgsfield (Mirelo SFX), ab 17.12.2026

Mattis hat am 17.12.2026 erlaubt, Soundeffekte mit Higgsfield zu erzeugen (Storyboard mit OK). Die folgenden
Dateien sind mit dem Modell `mirelo_text_to_audio` erzeugt und gehören zum Projekt (Higgsfield-Abo PLUS).
Je Ton wurden 2 Varianten erzeugt; genommen wurde die mit weniger Höhenschärfe, dann auf −6 dBFS Spitze
gebracht, Stille abgeschnitten, ausgeblendet und als OGG gespeichert. Kosten: `assets/credits_log.csv`.

| Datei | Beschreibung |
|---|---|
| `ui_move.ogg` | ganz leises Holz-Antippen (ersetzt Kenney tick_001) |
| `ui_confirm.ogg` | weiches Plopp mit warmem Glöckchen (ersetzt Kenney confirmation_001) |
| `ui_back.ogg` | gedämpftes Holzklopfen (ersetzt Kenney back_001) |
| `ready.ogg` | zwei aufsteigende Kalimba-Töne |
| `join.ogg` | helles sanftes Windspiel |
| `leave.ogg` | Windspiel absteigend |
| `trade_no.ogg` | sanfter tiefer Holzblock statt Fehlerton |
| `not_allowed.ogg` | doppeltes leises Holzklopfen |
| `your_turn.ogg` | sanfter Glockenton, Mensch ist am Zug |
| `end_turn.ogg` | Sanduhr-Klacken, Computer ist am Zug |
| `res_wood.ogg` | Ertrag Holz |
| `res_brick.ogg` | Ertrag Lehm |
| `res_wool.ogg` | Ertrag Wolle (leises Schaf) |
| `res_grain.ogg` | Ertrag Getreide |
| `res_ore.ogg` | Ertrag Erz |
| `dev_bought.ogg` | Pergament rollt auf |
| `storm.ogg` | Windböe mit fernem Donner (ersetzt Kenney lowFrequency_explosion_000) |
| `notify.ogg` | leiser Wassertropfen bei Hinweisen |
| `pause.ogg` | Rauschen mit Papier, Pause auf/zu |
| `vp.ogg` | Funkeln bei Längstem Handelsweg / Stärkster Wache |
| `build_road.ogg` | leises Holz-Antippen beim Straßenbau (ersetzt Kenney impactWood_light_000) |
| `build_settlement.ogg` | kurzes warmes Holzklopfen beim Siedlungsbau (ersetzt Kenney impactWood_medium_000) |
| `build_city.ogg` | tiefer Holzschlag beim Stadtbau (ersetzt Kenney impactWood_heavy_000) |
| `card_gain.ogg` | Karte gleitet weich auf den Tisch (ersetzt Kenney card-slide-1) |
| `card_draw.ogg` | Pergamentkarte vom Stapel ziehen (ersetzt Kenney card-place-1) |
| `card_discard.ogg` | Karten auf den Ablagestapel (ersetzt Kenney card-shove-1) |
| `trade_ok.ogg` | Abschluss jedes Handels: eine Karte gleitet über den Tisch (`card_gain.ogg`, leiser), danach zwei weiche Münzklänge (ersetzt Kenney handleCoins). 22.12.2026 (K-15) aus den eigenen Tönen neu gemischt: 0,85 s statt 0,27 s, Höhen gedämpft, −6 dBFS Spitze, weich ausgeblendet |
| `steal.ogg` | schneller Griff in den Lederbeutel (ersetzt Kenney handleSmallLeather) |
| `bonus.ogg` | weicher Marimba-Ton mit Funkeln (ersetzt Kenney jingles_HIT00) |

Die Töne der letzten 9 Zeilen sind in der Nacht 17./18.12.2026 entstanden (Freigabe ohne Storyboard für diese Nacht laut Koordinator), dazu wurden Stille und Vorlauf auf den besten Moment geschnitten und Höhen über 9 kHz sanft gedämpft. Die Kenney-Jingles `start.ogg` und `win.ogg` sowie die Würfeltöne bleiben: Mirelo lieferte für Melodien nur fast stumme Spuren, und die Würfel-Varianten waren nicht klar besser.

## Volksfähigkeiten (selbst gemischt, 19.12.2026)

Erzeugt mit `tools/make_ability_sfx.py`: berechnete Holz-, Glocken- und Horntöne, eigenes Werk des Projekts, dazu Klänge
aus diesem Ordner (Herkunft in den Tabellen oben und unten). Keine Downloads, keine Higgsfield-Credits. Sie ersetzen `ability.ogg`.

| Datei | Fähigkeit | Klang | verwendete Dateien |
|---|---|---|---|
| `ability_market_day.ogg` | Markttag (Handelsliga) | kleine Marktglocke, zwei Münzen | `trade_ok.ogg` |
| `ability_deep_shaft.ogg` | Tiefer Stollen (Bergvolk) | zwei dumpfe Hackenschläge mit Nachhall, tiefer Holzton | `res_ore.ogg`, `build_city.ogg` |
| `ability_pathfinder.ogg` | Pfadfinder (Waldläufer) | drei Schritte im Laub, drei aufsteigende Holztöne | keine |
| `ability_privateer.ogg` | Kaperfahrt (Seefahrerbund) | Welle, fernes Horn, Griff in den Beutel | `ambient_sea_wind.ogg` (CC0), `steal.ogg` |

## Schiffe und Händler (selbst gemischt, 19.12.2026)

Vollständig berechnet mit `tools/make_ship_sfx.py` (Rauschen, schwingende Holzkörper, Glocke, Zupfton), eigenes Werk des
Projekts. Keine Aufnahmen, keine Downloads, keine Higgsfield-Credits, nichts aus anderen Spielen.

| Datei | Klang |
|---|---|
| `ship_off_1..3.ogg` | Ablegen: Segel flattert, Holz knarrt |
| `ship_land_1..3.ogg` | Anlegen: sanftes Platschen, Rumpf stupst ans Holz |
| `ship_bell.ogg` | leise ferne Schiffsglocke (jedes sechste hörbare Ablegen) |
| `ship_sail.ogg` | Fahrt: Bugwasser mit leisem Knarren, nahtlose Schleife |
| `merchant.ogg` | Ankunft des Händlers: Schiffsglocke und vier gezupfte Töne |

Die Schiffstöne laufen auf dem Bus „Umgebung“, die Melodie auf „Effekte“.

## Klau-Minispiel (selbst gemischt, 22.12.2026)

| Datei | Klang | verwendete Dateien |
|---|---|---|
| `card_flip.ogg` | gezogene Karte gleitet heraus und dreht sich um: Kartenrascheln, nach 0,17 s ein weiches Plopp mit warmem Glöckchen; Tiefpass 7,5 kHz, auf etwa −27 LUFS wie `trade_ok.ogg` (ffmpeg loudnorm) | `card_draw.ogg`, `ui_confirm.ogg` (beide Higgsfield, siehe oben) |

Keine neuen Quellen und keine Higgsfield-Credits: nur die beiden vorhandenen Dateien, gemischt mit ffmpeg.

## Umgebungsgeräusche (CC0, Freesound)

| Datei | Quelle | Lizenz |
|---|---|---|
| `ambient_sea_wind.ogg` | Meer: Freesound 521602 von Archos; Wind: Freesound 181253 von mario1298. Je 60 s ausgeschnitten, Ende in den Anfang überblendet (nahtlose Schleife), gemischt, auf etwa −30 LUFS gesenkt | CC0 1.0 |
| `ambient_gull.ogg` | Möwe: Freesound 166707 von Snapper4298, nur linker Kanal (die Kanäle löschen sich beim Mischen auf Mono aus), auf etwa −28 LUFS gesenkt | CC0 1.0 |

Beide laufen leise unter der Musik auf dem Bus „Umgebung“ (Regler „Umgebung“ in den Optionen); die Möwe ertönt alle 18 bis 45 Sekunden mit leicht veränderter Tonhöhe.
