# Aufbau-Inhalt: Gebäude-Bibliothek

Low-Poly-Gebäude aus dem Code für den neuen Aufbau (docs/aufbau_neu.md). Eigenständig: hängt an keiner
Spieldatei, nichts im Spiel benutzt sie bisher. Der Aufbau bindet sie über `gebaeude.gd` ein.

- Maßstab: 1 Einheit = etwa 1 m, ein Insulaner ist etwa 1,8 hoch. Ursprung am Boden in der Mitte, Eingang nach +Z.
- Farben an den Ecken, eine Fläche je Mesh, **ein Material für alle Gebäude** (MultiMesh-tauglich).
- Dieselbe Farbe steht zusätzlich roh in CUSTOM0 (RGBA8, a = 1), wie bei den Figuren (#486): Wer Gebäude als
  MultiMesh zeichnet, liest sie im Web/iPad (GLES3) im eigenen Shader von dort.
- Feinheit: 500 bis 3.000 Dreiecke je Gebäude, im Schnitt etwa 1.500 (Test: unter 2.200). Dächer in
  Schindelreihen mit Windbrettern, Sparrenköpfen und rundem First, Türen mit Fugen, Bändern und Knauf, Fenster
  mit Kreuz, Sims und Läden in Volksfarbe, Kamine mit Kopf und Tonrohren, Kegeldächer in drei Lagen. Was im Dorf
  groß genug ist, um rund zu wirken (ab etwa 0,3 m Radius), bekommt mehr Ecken; Kleinteile bleiben kantig.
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

`Gebaeude.rauch(typ)` nennt die Stelle, an der am fertigen Bau Rauch aufsteigt (der Kaminkopf), im Bezug des
Gebäudes; `Vector3.ZERO` heißt kein Rauch. Den Rauch selbst zeichnet der Aufbau.

Ab Runde 4 trägt jede Art in `ARTEN` zusätzlich `"stufe"`: ab welcher Rathaus-Stufe (1–5) sie freigeschaltet
ist. `Gebaeude.rathausstufe(typ)` liest sie (Arten ohne Angabe: 1). Gruppen: `dorf`, `arbeit`, `militaer`,
`wahrzeichen`, `zier`. Kosten und Wirkung setzt der Kern, nicht die Bibliothek.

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
| `acker` | Kornmühle (Mühle mit Speicher) | 2,8 |
| `pferch` | Schafstall mit Pferch | 2,8 |
| `schmiede` | Schmiede (Waffen) | 2,2 |
| `kaserne` | Kaserne (Einheiten) | 2,6 |
| `wachturm` | Wachturm | 1,6 |
| `palisade` | Palisade, Abschnitt von 4 Einheiten entlang X | 2,0 |
| `palisadentor` | Palisadentor, gleiche Länge | 2,0 |
| `steinmauer`, `steinmauertor` | Steinmauer und Tor, Abschnitt von 4 Einheiten entlang X | 2,0 |
| `steinturm`, `eckturm` | Steinwachturm, Eckbastion | 1,8 / 2,2 |
| `markt`, `brunnen`, `werkstatt`, `taverne` | Markt, Brunnen, Werkstatt, Taverne | 2,8 / 1,6 / 2,4 / 2,6 |
| `kornspeicher` | Kornspeicher auf Pilzsteinen, Strohdach, Tor im Giebel mit Rampe | 2,8 |
| `jaegerhuette` | Jägerhütte: Blockhaus, Trockengestell mit Fellen, Feuerstelle | 2,3 |
| `ziegelei` | Ziegelei: Brennofen mit Schlot, Trockenschuppen, Ziegelstapel | 2,8 |
| `heilerhaus` | Heilerhaus mit Kräutergarten und Bienenkorb | 2,6 |
| `bauernkate` | Bauernkate: niedrige Fachwerkkate unter Strohdach, Kohlbeet (Stufe 1) | 2,2 |
| `reihenhaus` | Fachwerk-Reihenhaus: drei schmale Giebelhäuser Wand an Wand (Stufe 2) | 3,0 |
| `stadthaus` | Stadthaus: Steingeschoss mit Ladenfenster, vorkragendes Fachwerk (Stufe 3) | 2,4 |
| `rundhaus` | Rundhaus: Wohnturm mit Kegeldach und Außenkamin (Stufe 3) | 2,1 |
| `herrenhaus` | Herrenhaus: Mittelbau, zwei Giebelflügel, Säulenvorbau, Fahne (Stufe 5) | 3,4 |
| `speicherhaus` | Speicherhaus: hoher Warenspeicher, drei Ladeluken, Kranbalken (Stufe 2) | 2,5 |
| `backhaus` | Backhaus mit Kuppelofen und Brottisch (Stufe 2) | 2,4 |
| `koehlerei` | Köhlerei: rauchender Erdmeiler, Köhlerzelt, Kohlehaufen (Stufe 1) | 2,6 |
| `imkerei` | Imkerei: Bretterhütte, Bienenstand mit Strohkörben, Blumenwiese (Stufe 1) | 2,3 |
| `weberei` | Weberei mit Trockengerüst, Färbebottichen und Spinnrad (Stufe 2) | 2,6 |
| `toepferei` | Töpferei: Brennofen, Werkstatt mit Drehscheibe und Krügen (Stufe 2) | 2,4 |
| `steinmetz` | Steinmetzhütte mit Dreibein-Kran und Säulentrommeln (Stufe 2) | 2,5 |
| `saegewerk` | Sägewerk: offener Schuppen mit Gattersäge, Bretter- und Stammstapel (Stufe 2) | 3,0 |
| `raeucherhaus` | Räucherhaus: schmaler Bretterturm mit Dachreiter, Schinkengestell (Stufe 2) | 2,0 |
| `gerberei` | Gerberei mit Lohgruben und Spannrahmen (Stufe 3) | 2,7 |
| `brauerei` | Brauerei: Sudhaus mit Kupferkessel, Fassstapel, Hopfenstangen (Stufe 3) | 2,8 |
| `uebungsplatz` | Übungsplatz: Sandplatz mit Strohpuppen, Zielscheibe, Fahne (Stufe 1) | 2,6 |
| `bogenturm` | Bogenschützenturm: Balkengerüst mit Wehrkammer und Zeltdach (Stufe 2) | 1,8 |
| `schildmacherei` | Schildmacherei mit bemalten Schilden an der Wand (Stufe 2) | 2,4 |
| `waffenkammer` | Waffenkammer: gedrungener Steinbau, Eisentor, Speergestell (Stufe 3) | 2,4 |
| `signalturm` | Signalturm: schlanker Steinturm mit Feuerkorb (Stufe 3) | 1,7 |
| `reiterstall` | Reiterstall mit Halbtüren, Pferden, Tränke (Stufe 4) | 3,1 |
| `zeughaus` | Zeughaus: Arsenal mit Treppengiebeln, Ecktürmchen, Balliste (Stufe 5) | 3,3 |
| `kraeutergarten` | Kräutergarten: Hochbeete, Rosenbogen, Vogelscheuche (Stufe 1) | 2,4 |
| `marktsaeule` | Marktsäule mit Laternenhäuschen und Bannern (Stufe 2) | 1,5 |
| `torbogen` | Torbogen: Steinbogen mit Ziegelkrone und Bannern (Durchgang entlang Z) (Stufe 2) | 2,3 |
| `kapelle` | Kapelle mit Apsis und Glockentürmchen (Stufe 3) | 2,6 |
| `goepel` | Göpelmühle: rundes Mühlenhaus, ein Esel dreht den Göpel (Stufe 3) | 2,9 |
| `buehne` | Theaterbühne mit Kulisse, Vorhängen und Bänken (Stufe 3) | 2,8 |
| `zunfthaus` | Zunfthaus: hohes Giebelhaus mit Treppengiebel und Zunftzeichen (Stufe 4) | 2,7 |
| `badehaus` | Badehaus mit Kuppel, Kesselhaus und Zuber (Stufe 4) | 2,8 |
| `denkmal` | Denkmal: Stufensockel, Insulaner mit Banner (Stufe 4) | 1,7 |
| `gildenhalle` | Gildenhalle: Laubengang, Fachwerksaal, Dachreiter (Stufe 5) | 3,5 |
| `wahrzeichen` | Wahrzeichen des Volks, dem die Farbe gehört | 4,0 |
| `wahrzeichen_handelsliga` … `_seefahrerbund` | Kontor, Bergfried, Hüterbaum, Leuchtfeuer | 4,0 |

## Dateien

- `gebaeude.gd` – Schnittstelle, Typen, Stil je Volk, Materialien.
- `g_kit.gd` – Baukasten (Kasten, Walze, Kugel, Keil, Haus mit Satteldach, Bau-Zustände; einzeln nutzbar:
  `satteldach`, `kegeldach`, `tuer`, `fenster`, `kaminkopf`; `giebelhaus` = Haus mit dem Giebel nach vorn,
  `fenster_um` = Fenster an runder oder seitlicher Wand).
- `g_zivil.gd`, `g_militaer.gd`, `g_wahrzeichen.gd`, `g_neu.gd`, `g_runde3.gd`, `g_runde4.gd`, `g_runde5.gd`,
  `g_runde6.gd`, `g_runde7.gd` – die Gebäude.
- `demo_gebaeude.gd` + `scenes/aufbau/demo_gebaeude.tscn` – Demo, Tasten 1–9 wechseln die Ansicht, Pfeil
  links/rechts blättert durch alle.
- Test: `godot --headless --audio-driver Dummy --path . res://tests/aufbau_gebaeude_test.tscn`
  (läuft in der CI-Reihe „aufbau“).
- Vorschaubilder: `… --screen 1 --resolution 1600x900 res://scenes/aufbau/demo_gebaeude.tscn -- --shots=<ordner>`
  (je Ansicht ein Bild) oder `-- --einzeln=<ordner> [--typen=kornspeicher,ziegelei]` (je Gebäude ein Bild).

Ein neues Gebäude: Funktion in einer der `g_*.gd` (zuerst `b.platz(breite, tiefe, höhe)`), Zeile in
`ARTEN` (mit `stufe`) und im `match` von `_bauen()`, dazu der Typ in einer Gruppe der Demo (`GRUPPEN`).
