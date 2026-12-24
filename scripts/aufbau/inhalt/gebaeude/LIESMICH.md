# Aufbau-Inhalt: Gebäude-Bibliothek

Low-Poly-Gebäude aus dem Code für den neuen Aufbau (docs/aufbau_neu.md). Eigenständig: hängt an keiner
Spieldatei, nichts im Spiel benutzt sie bisher. Der Aufbau bindet sie über `gebaeude.gd` ein.

- Maßstab: 1 Einheit = etwa 1 m, ein Insulaner ist etwa 1,8 hoch. Ursprung am Boden in der Mitte, Eingang nach +Z.
- Farben an den Ecken, eine Fläche je Mesh, **ein Material für alle Gebäude** (MultiMesh-tauglich).
- Keine Texturen, keine Konturen, keine Higgsfield-Credits.

## Schnittstelle

```gdscript
const Gebaeude = preload("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")

var mesh := Gebaeude.mesh("kaserne", volksfarbe)        # fertiges Gebäude, je Typ und Farbe einmal gebaut
var mat := Gebaeude.material()                          # das eine Material
var bau := Gebaeude.material_schnitt()                  # je Baustelle: Uniform "cut" = Höhe, darüber unsichtbar
bau.set_shader_parameter("cut", fortschritt * Gebaeude.hoehe("kaserne", volksfarbe))
var r := Gebaeude.radius("kaserne")                     # Platzbedarf am Boden
```

Die Volksfarbe färbt Dach, Fahne, Band und Banner; Holz, Putz, Stein und Bretter folgen der Bauart des Volks
(`BAUART`, über die nächstliegende Volksfarbe gewählt).

Zusätzlich gibt es gebaute Bau-Zustände: `Gebaeude.mesh_stufe(typ, volksfarbe, stufe)` mit 0 Grundriss (Steinreihe,
Schnüre, Baustoff), 1 halbfertig (Gerüst, halbe Wände, Sparren), 2 fertig.

## Typen

| Typ | Gebäude | Radius |
| --- | --- | --- |
| `dorfplatz` | Dorfplatz (Halle mit Glockentürmchen) | 3,4 |
| `huette` | Wohnhaus klein | 2,0 |
| `wohnhaus_mittel` | Wohnhaus mittel | 2,5 |
| `wohnhaus_gross` | Wohnhaus groß | 3,0 |
| `lager` | Lagerhaus | 2,1 |
| `holzfaeller` | Holzfällerhütte | 2,5 |
| `bergwerk` | Bergwerkshaus mit Stollenmund | 2,9 |
| `lehmhuette` | Lehmhütte mit Brennofen | 2,5 |
| `acker` | Kornspeicher mit Mühle | 2,8 |
| `pferch` | Schafstall mit Pferch | 2,8 |
| `schmiede` | Schmiede (Waffen) | 2,2 |
| `kaserne` | Kaserne (Einheiten) | 2,6 |
| `wachturm` | Wachturm | 1,6 |
| `palisade` | Palisade, Abschnitt von 4 Einheiten entlang X | 2,0 |
| `palisadentor` | Palisadentor, gleiche Länge | 2,0 |
| `wahrzeichen` | Wahrzeichen des Volks, dem die Farbe gehört | 4,0 |
| `wahrzeichen_handelsliga` … `_seefahrerbund` | Kontor, Bergfried, Hüterbaum, Leuchtfeuer | 4,0 |

## Dateien

- `gebaeude.gd` – Schnittstelle, Typen, Stil je Volk, Materialien.
- `g_kit.gd` – Baukasten (Kasten, Walze, Kugel, Keil, Haus mit Satteldach, Bau-Zustände).
- `g_zivil.gd`, `g_militaer.gd`, `g_wahrzeichen.gd` – die Gebäude.
- `demo_gebaeude.gd` + `scenes/aufbau/demo_gebaeude.tscn` – Demo, Tasten 1–6 wechseln die Ansicht.
- Test: `godot --headless --audio-driver Dummy --path . res://tests/aufbau_gebaeude_test.tscn`
  (noch nicht in der CI-Reihe „aufbau“ – der Eintrag in `.github/workflows/tests.yml` fehlt absichtlich, weil diese
  Bibliothek keine bestehende Datei ändert).
- Vorschaubilder: `… --screen 1 --resolution 1600x900 res://scenes/aufbau/demo_gebaeude.tscn -- --shots=<ordner>`

Ein neues Gebäude: Funktion in `g_zivil.gd` oder `g_militaer.gd` (zuerst `b.platz(breite, tiefe, höhe)`), Zeile in
`ARTEN` und im `match` von `_bauen()`.
