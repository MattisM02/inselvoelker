# Ton-Bus für Aufbau NEU (`scripts/dorf/ton/`)

Der Kern meldet, **was** geschieht – der Bus entscheidet, **wie** es klingt. Solange Mattis keine echten Töne
freigegeben hat, spielt der Bus leise **Platzhalter aus dem Code** (kurze Pieptöne, Klopfer, Rauschen; keine Dateien,
keine Credits). Wunschliste und Freigabe: `docs/aufbau_toene.md`.

| Datei | Zweck |
| --- | --- |
| `dorf_ton.gd` | der Bus: Ereignisse, Drossel, Lautstärke nach Besitzer und Entfernung, Übersetzung der Spielereignisse |
| `ton_platzhalter.gd` | erzeugt die Platzhalter-Töne (PLATZHALTER, verschwinden je Ton, sobald eine Datei da ist) |
| `ton_geraeusche.gd` | Klänge aus dem Code je Ereignis und Volk (Rezepte), ohne Dateien |
| `dorf_atmo.gd` | ruhige Ebene: Wind, Laub, Regen, Grillen, Vögel, Eule, Falke, ferne Dorfarbeit, abhängig von Zoom, Tageszeit, Wetter, Landschaft |
| `ton_probe.gd` | spielt alle Ereignisse nacheinander vor, danach sechs Atmosphären (zum Anhören, mit Fenster) |
| `ton_messung.gd` | misst jeden Klang (Spitze, Lautheit, Helligkeit, Bauzeit) und schreibt ihn auf Wunsch als WAV |
| `tests/dorf_ton_test.gd` | prüft, dass alles feuert (CI-Reihe `aufbau`) |

## Einbau (macht der Kern-Owner, `d_screen.gd`)

Der Bus ist noch **nicht** eingehängt – `d_screen.gd` gehört dem Kern. Es braucht drei Stellen:

```gdscript
const DorfTon = preload("res://scripts/dorf/ton/dorf_ton.gd")
var ton: DorfTon

# in _ready(), nach game.event.connect(_on_game_event):
ton = DorfTon.new()
add_child(ton)
ton.verbinde(game, me)          # alles aus d_game.event kommt ab jetzt von selbst

# in _process(): wo man hinhört (Kamerapunkt am Boden), sonst klingt alles gleich nah
ton.ohr = world.cam_at
```

Damit nichts doppelt klingt, entfallen dann die geliehenen Töne in `d_screen.gd` an genau diesen Stellen:
`Audio.play("bonus")` bei `built` und `guard`, `Audio.play("build_settlement")` nach `build` und `rally`,
`Audio.play("build_road")` nach `path`/`decor`, `Audio.play("ui_confirm")` in `_send()`, `Audio.play("ui_back")` in
`_recall()` und nach `raze`. Die Töne der Leiste (`ui_move`, `ui_confirm` beim Blättern, `pause`) bleiben.

## Was von selbst kommt (`verbinde`)

`d_game.event` → Ereignis am Bus. Volk (`volk`) und – bei Gebäuden – Ort (`x`, `z`) hängt der Bus selbst an.

| Spiel meldet | Bus-Ereignis | Unterart (`art`) |
| --- | --- | --- |
| `placed` | `bau_gesetzt` | |
| `built` | `gebaeude_fertig` | |
| `canceled` | `bau_abgebrochen` | |
| `path` | `weg_gelegt` | |
| `decor` | `schmuck_gesetzt` | |
| `razed` | `abgeraeumt` | |
| `sent` | `befehl_bestaetigt` | |
| `recalled` | `befehl_zurueck` | |
| `rally` | `banner_gesetzt` | |
| `born` | `ausbildung_fertig` | `bewohner` |
| `enlisted` | `ausbildung_start` | `waechter` |
| `guard` | `ausbildung_fertig` | `waechter` |
| `forged` | `waffe_fertig` | |
| `gone` | `quelle_erschoepft` | |
| `stored` | `last_abgelegt` | `holz`, `lehm`, `wolle`, `getreide`, `stein` |

Wunsch an den Kern (kleine Lücken, kein Muss): `train` meldet bisher nichts – ein `event.emit("queued", {"p": p})`
ließe `ausbildung_start` (Bewohner) von selbst kommen; `gone` und `born`/`guard`/`sent` könnten `x`/`z` mitgeben,
dann klingen sie ortsabhängig.

## Was der Owner selbst meldet

Diese Ereignisse kennt nur die Ansicht. Jeweils eine Zeile an der genannten Stelle:

| Ereignis | Wo auslösen | Aufruf |
| --- | --- | --- |
| `bewohner_gewaehlt` | Zeiger wählt einen Insulaner (`d_screen.gd`, Auswahl/Hover wird zur Wahl) | `ton.melde("bewohner_gewaehlt", {"p": me, "volk": volk})` |
| `einheit_gewaehlt` | Zeiger wählt einen Wächter oder einen Trupp | `ton.melde("einheit_gewaehlt", {"p": me, "volk": volk})` |
| `gebaeude_gewaehlt` | Zeiger wählt ein Gebäude | `ton.melde("gebaeude_gewaehlt", {"p": me, "art": typ})` |
| `ausbildung_start` | nach erfolgreichem `game.cmd(me, "train", …)` (bis der Kern `queued` meldet) | `ton.melde("ausbildung_start", {"p": me, "volk": volk, "art": "bewohner"})` |
| `befehl_abgelehnt` | überall, wo heute `Audio.play("not_allowed")` steht (erst mit echtem Ton umstellen) | `ton.melde("befehl_abgelehnt", {"p": me})` |
| `abbau_treffer`, `bau_treffer`, `last_abgelegt`, `schritt` | `d_world.gd`, dort wo heute `puff(…)` die Späne wirft: `FigPosen.ereignisse(nr, alt, neu)` liefert die Namen der fälligen Augenblicke (dieselbe Schleife auch für Hammer und Tragen nutzen) | `for e in …: ton.melde_figur(e, art, {"p": p, "x": pos.x, "z": pos.z})` – `art` aus `nd.kind` = `holz`/`stein`/`lehm`/`getreide`/`wolle`, beim Hammer `bau` |
| `tier` | `TierLeben.aufgescheucht(id)`, später Hoftiere | `ton.melde("tier", {"art": "wild", "x": x, "z": z})` |
| `donner` | `Wetter.donner(staerke)` | `ton.melde("donner", {"art": "nah"})` |
| `kampf` | sobald es Kampf gibt: Treffer, Schildschlag, Fall | `ton.melde("kampf", {"art": "treffer", "x": x, "z": z})` |
| `warnung` | Gegner in Sicht / Dorf wird angegriffen | `ton.melde("warnung", {"p": me})` |
| `sieg`, `rueckzug` | Ende eines Kampfes | `ton.melde("sieg", {"p": me})` |

`melde()` gibt `false` zurück und warnt, wenn der Name nicht in `DorfTon.EREIGNISSE` steht.

## Regeln des Busses

- **Signal `ereignis(name, daten)`** feuert bei jeder Meldung – auch wenn der Ton gedrosselt, zu weit weg oder stumm
  ist. Daran können Staub, Rütteln oder später Untertitel hängen.
- **Drossel:** je Ereignis (und Unterart) ein Mindestabstand (`abstand` in ms). Zwanzig Holzfäller ergeben kein
  Maschinengewehr.
- **Besitzer:** Mit `p` ≠ `ich` klingt ein Ereignis 9 dB leiser; Stimmen und Befehle (`nur_ich`) hört nur der Besitzer.
- **Entfernung:** Mit `x`/`z` und gesetztem `ohr` wird der Ton leiser, ab `HOERWEITE` (60) entfällt er.
- **Lautstärke:** Bus „Effekte“ (Regler in den Optionen). Platzhalter liegen zusätzlich 8 dB tiefer.
- **Dichte:** ab dem dritten Ton innerhalb von 350 ms wird jeder weitere 1,5 dB leiser (höchstens 7 dB).
- **Zehn Stimmen:** frei zuerst; sind alle belegt, verdrängt ein Ton nur Unwichtigeres (Schritt < Abbau < Bau < Befehl < Wehr).
- **Abwechslung:** Klänge aus dem Code haben bis zu vier Geschwister (leicht andere Tonlage, Nachklang, Stärke);
  der Bus wählt zufällig, nie zweimal dasselbe hintereinander, dazu ±0,6 dB und ±2,5 % Tonlage. Fanfaren bleiben eine.
- **Vorbau im Hintergrund:** alle Klänge entstehen nach dem Start in einem Arbeitsthread, das eigene Volk zuerst.
  Im Web ohne Threads einer je Bild und nur, wenn das Bild flüssig ist (dann nur Geschwister des eigenen Volkes).
- **Ohne Fenster** (Tests, `--headless`) wird nichts abgespielt, nur gezählt (`gemeldet`, `gespielt`).

## Echte Töne einsetzen (nach Mattis' OK)

Datei nach `assets/sfx/dorf/` legen – der Bus nimmt sie von selbst statt des Platzhalters, die genaueste zuerst:

```
<ereignis>_<art>_<volk>.ogg   z. B. ausbildung_fertig_waechter_bergvolk.ogg
<ereignis>_<volk>.ogg         z. B. bewohner_gewaehlt_waldlaeufer.ogg
<ereignis>_<art>.ogg          z. B. abbau_treffer_holz.ogg
<ereignis>.ogg                z. B. gebaeude_fertig.ogg
```

Mehrere Varianten heißen `…_1.ogg` bis `…_4.ogg`; der Bus wählt zufällig. Mono, 44,1 kHz, ohne Stille am Anfang.
Schleifen (Wald, Wind, Regen, Mühle, Feuer) sind keine Ereignisse und laufen nicht über den Bus – sie kommen mit dem
Paket „Umgebung“ als eigener kleiner Baustein.

## Anhören

```
godot --path . --screen 1 -s res://scripts/dorf/ton/ton_probe.gd
```

Spielt jedes Ereignis mit jeder Unterart einmal, nennt es in der Konsole und beendet sich.


## Reihenfolge, was klingt (seit Runde 3)

1. echte Stimme des Volkes (`assets/sounds/aufbau/stimmen/<volk>/<ereignis>[_<art>]_<n>.ogg|wav`, Namen: `docs/aufbau_stimmen_aufnahme.md`)
2. echte Geräusch-Datei (`assets/sounds/aufbau/geraeusche/…`, dann `assets/sfx/dorf/…`, Namensregel wie bei `ton_fuer`)
3. Klang aus dem Code (`ton_geraeusche.gd`, je Volk gefärbt)
4. Platzhalter-Piepton (nur noch für die reinen Stimmen-Ereignisse ohne Aufnahme)

Mit Stimme spielt zusätzlich das Geräusch (Klirren, Tür, Glocke), die Stimme ersetzt nur den Platzhalter.

## Klangbild der Klänge aus dem Code (Runde 4)

Jedes Rezept in `ton_geraeusche.gd` ist mehrschichtig: Anschlag (kurzes gefiltertes Rauschen), Körper (abklingende
Teiltöne mit weichem Einschwingen, bei Metall mit leichter Schwebung), Nachspiel (Späne, Staub, Kies, Schepper).
Neue Bausteine: `glocke` (Bronzeglocke mit Brummton und Terz), `zupf` (gezupfte Saite wie eine Laute, für Fertig,
Ausbildung, Sieg), `horn` wird lauter heller und schwingt nach dem Einsatz sanft. Danach für alle gleich:

1. Rumpeln unter 40 Hz und Schärfe über `hell` (Rezept, sonst 8,5 kHz) weg,
2. Spitzen weich gerundet (tanh), keine harten Knackse,
3. kleiner Raumhall (`hall` im Rezept, je Volk mehr oder weniger: Bergvolk Steinhalle, Waldläufer offener Wald),
4. Lautheit statt Spitze angeglichen: alle Klänge zielen auf −18 dB, `pegel` verschiebt (Schritt −11, Auswahl −7,
   Bau 0). Früher waren Hörner 10 dB lauter als Axthiebe, jetzt liegen sie beieinander.

Messen und anhören: `godot --headless --audio-driver Dummy --path . -s res://scripts/dorf/ton/ton_messung.gd -- <ordner>`.

## Einbau der Atmosphäre (macht der Kern-Owner, `d_screen.gd`, eine Zeile je Bild)

```gdscript
ton.umgebung(world.cam_dist, world.hour, wetter_art, wetter_staerke, "wiese")   # Biom: wiese wald fels lehm korn heide
```

`wetter_art`/`wetter_staerke` stehen in `world.wetter.stand()` (`art`, `staerke`). `umgebung()` legt den Boden-Bus (`DorfBoden`,
Tiefpass) und die ruhige Ebene (Bus „Umgebung“) selbst an. Ohne Aufruf bleibt alles beim Alten (Zoom 0, keine Atmosphäre).
Pause: `ton.atmo.hoerbar = false`.

Was die ruhige Ebene spielt: Schleifen von 6–12 s (Wind mit ungleichen Böen, Laub in Wald/Wiese/Korn/Heide, Regen
mit Tropfen, zwei Grillen), Morgenchor 5–8 Uhr, Amsel morgens und abends, Spatzen, Meisen, im Wald die Taube, nachts
die Eule, ganz oben selten der Falke. Bauen und Abbau im eigenen Dorf rufen von selbst `atmo.belebe()` auf: dann klopft
es tags leise aus der Ferne, auf Wiese und Heide bimmelt eine Schafglocke; nach etwa anderthalb Minuten Ruhe verklingt
das. Tageszeiten blenden weich (Morgengrauen 4:30–6:30, Dämmerung 18:00–19:30), die Vogelschar passt sich in etwa
sechs Sekunden an.
