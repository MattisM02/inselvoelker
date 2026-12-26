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

## Ausbau-Stufen

Sichtbare Aufwertung: Für aufwertbare Gebäude gibt es je Ausbau-Stufe (`lvl` im Spiel, 1 … max) ein eigenes,
fertiges Modell. Jede höhere Stufe ist auf einen Blick mächtiger: höher, ein Geschoss mehr, mehr Stein, Zinnen,
Erker, Fahnen und Banner in Volksfarbe.

```gdscript
static func mesh_ausbau(typ: String, volksfarbe: Color, stufe: int) -> Mesh
static func hoehe_ausbau(typ: String, volksfarbe: Color, stufe: int) -> float
static func max_ausbau(typ: String) -> int                  # 1 = keine Ausbau-Variante
static func rauch_ausbau(typ: String, stufe: int) -> Vector3  # Kaminkopf der Stufe, ZERO = kein Rauch
```

```gdscript
var n := clampi(lvl, 1, Gebaeude.max_ausbau(typ))            # klemmt die Bibliothek auch selbst
mi.mesh = Gebaeude.mesh_ausbau(typ, volksfarbe, n)           # beim Ereignis „aufgewertet“ einfach tauschen
bau.set_shader_parameter("cut", fortschritt * Gebaeude.hoehe_ausbau(typ, volksfarbe, n))
var qualm := Gebaeude.rauch_ausbau(typ, n)
```

- **Stufe 1 ist das heutige Modell:** `mesh_ausbau(typ, farbe, 1)` gibt genau `mesh(typ, farbe)` zurück (dasselbe
  Objekt), `hoehe_ausbau(…, 1)` ist `hoehe(…)`, `rauch_ausbau(typ, 1)` ist `rauch(typ)`.
- **Klemmen:** Stufen unter 1 zählen als 1, Stufen über `max_ausbau(typ)` als die höchste.
- **Rückfall:** Typen ohne Ausbau-Variante (`max_ausbau` = 1, auch unbekannte Typen in `max_ausbau`) liefern in
  jeder Stufe `mesh(typ, farbe)`.
- **Nicht verwechseln:** `mesh_stufe(typ, farbe, 0/1/2)` ist der Bau-Fortschritt (Grundriss, halbfertig, fertig),
  `ARTEN[typ]["stufe"]` / `rathausstufe(typ)` die Freischaltung über das Rathaus. Die Ausbau-Stufen haben eine
  eigene Tabelle (`g_ausbau.gd`, `STUFEN`) und ändern an beidem nichts. Ausbau-Modelle gibt es nur fertig; für den
  Umbau reicht der Schnitt (`material_schnitt`, `cut` bis `hoehe_ausbau`).
- **Gleicher Bauplatz:** Jede Stufe bleibt im Radius des Typs (`radius(typ)`, wie die Grundmodelle höchstens
  0,45 darüber) und steht mit dem Eingang nach +Z am selben Fleck. Der Kern braucht dafür kein `up.scale` und
  kein `up.look` mehr – Modell tauschen genügt.
- **Türme bleiben Mauerglieder:** Wachturm, Steinwachturm und Bogenschützenturm behalten in jeder Stufe den Fuß
  der Stufe 1 (gleiche Breite entlang der Mauer auf Mauerhöhe: 1,05 / 1,35 / 0,96 halbe Breite). Sie wachsen
  nach oben und kragen erst über der Mauerkrone aus.
- Ein Material, Farbe an den Ecken und roh in CUSTOM0 wie überall; je Typ, Farbe und Stufe einmal gebaut.
- Feinheit: 500 bis 3.000 Dreiecke je Ausbau-Modell (im Schnitt etwa 2.370; die Bibliothek bleibt mit ihnen im
  Schnitt unter 2.200). Dafür haben Dach, Haus und Fenster in `g_ausbau_teile.gd` sparsame Fassungen ohne die
  Kleinteile, die man aus der Spielkamera nicht sieht.

| Typ | Stufen | Stufe 2 | Stufe 3 |
|---|---|---|---|
| `wachturm` | 3 | Steingeschoss, Bretterschaft, Wehrgang mit Zinnen und Schilden, größere Fahne | Bergfried: Steinschaft, Erker, Zinnenkranz auf Kragsteinen, Turmstube, Spitzdach, Standarte |
| `steinturm` | 3 | höher, Kragsteine, Zinnen mit Kappen, steiles Kegeldach, Banner | Bergfried: vier Ecktürmchen, Erker, runder Aufsatz mit Spitzhelm, Standarte |
| `bogenturm` | 3 | zwei Lagen Gerüst, verschlagener Fuß, Schilde | Steinfuß, Schützengang, steiles Dach, Banner |
| `huette` | 3 | Fachwerkhaus mit Obergeschoss und Gaube | Bürgerhaus: Steingeschoss, vorkragendes Fachwerk, Zwerchgiebel |
| `bauernkate` | 3 | größere Kate, Gaube, Garten | Bauernhof: Steingeschoss, Fachwerk, Taubenschlag |
| `reihenhaus` | 3 | ein Geschoss höher, Erker | Steinlauben, Treppengiebel, Banner, Kranbalken |
| `rundhaus` | 3 | drittes Geschoss, weites Dach, Wimpel | Wohnturm mit Umgang, Treppenturm und Fahne |
| `stadthaus` | 3 | zweites Fachwerkgeschoss, Erker | vier Geschosse, Schaugiebel, Eckerker |
| `herrenhaus` | 3 | ein Geschoss höher, Balkon, Gauben | Schloss: runde Ecktürme, Mittelgiebel, Säulenportal, Dachreiter |
| `acker` (Kornmühle) | 3 | höhere Mühle mit Galerie, längere Flügel | Steinmühle, großer Speicher mit Kranbalken, Fahne |
| `pferch` (Schafstall) | 3 | Stall mit Heuboden, mehr Schafe, Wollballen | Steinstall, Scherschuppen, gemauerter Pferch |
| `schmiede` | 3 | mächtige Esse, Schindelvordach auf Steinpfeilern | Meisterschmiede: Fachwerk-Obergeschoss, Doppelschlot, Zunftzeichen |
| `schildmacherei` | 3 | Obergeschoss, Wappenschild, gestreiftes Vordach | Steingeschoss, vergoldetes Wappen, Schauwand, Banner |
| `goepel` | 3 | Steinbrüstung, Dachlaterne, zwei Esel | Steinpfeiler, Obergeschoss, Doppeldach, Fahne |

Das Rathaus (`dorfplatz`) hat fünf Stufen: 1 Halle mit Glockentürmchen (heutiges Modell) · 2 steinernes
Erdgeschoss, vorkragendes Fachwerk-Obergeschoss, Vorbau, größeres Glockentürmchen · 3 Laubengang und Uhrturm mit
Glockenstube · 4 drei Geschosse zwischen Treppengiebeln, Balkon, Spitzhelm, Gauben · 5 Prachtbau auf einer
Terrasse mit Freitreppe, runden Ecktürmen, Säulenportal, Umgang, Laterne und Gold.

Höhen (zum Abschätzen von Kamera und Schatten): Rathaus 8,7 / 11,1 / 13,2 / 16,3 / 17,5 · Wachturm 8,3 / 11,4 /
14,9 · Steinwachturm 10,4 / 13,7 / 16,5 · Bogenschützenturm 6,5 / 9,7 / 13,1. `Gebaeude.ausbau_text(typ, stufe)`
nennt kurz, was die Stufe zeigt (für Demo und Doku, kein Spieltext).

- Demo: `godot --path . --audio-driver Dummy --screen 1 res://scripts/aufbau/inhalt/gebaeude/demo_ausbau.tscn`
  (je Typ eine Reihe mit allen Stufen und Maßfiguren, Pfeil links/rechts blättert). Vorschaubilder mit
  Beschriftung unter dem Bild: `… --resolution 1600x900 … -- --shots=<ordner> [--typen=wachturm,dorfplatz]` (je Typ
  ein Bild) oder `-- --einzeln=<ordner>` (je Typ und Stufe ein Bild).
- Test: `godot --headless --audio-driver Dummy --path . res://scripts/aufbau/inhalt/gebaeude/ausbau_test.tscn`
  (mit `-- --werte` druckt er Höhe, Dreiecke und Ausdehnung je Stufe). Dieselben Prüfungen (`ausbau_pruefung.gd`)
  laufen im Test der Bibliothek mit, also in der CI-Reihe „aufbau“.
- Eine neue Ausbau-Stufe: Funktion in einer `g_ausbau_*.gd` (zuerst `b.platz(…)`, Rückgabe = Stelle des Rauchs),
  Zeile in `STUFEN`, `BESCHREIBUNG` und im `match` von `g_ausbau.gd`.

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
- `g_ausbau.gd` – Tabelle und Verteiler der Ausbau-Stufen; `g_ausbau_wehr.gd` (Türme), `g_ausbau_rathaus.gd`,
  `g_ausbau_wohnen.gd`, `g_ausbau_arbeit.gd` – die Modelle; `g_ausbau_teile.gd` – gemeinsame Bauteile (Banner,
  Zinnen, Fugen, Erker, Uhr, sparsames Dach/Haus/Fenster). `demo_ausbau.gd/.tscn`, `ausbau_test.gd/.tscn`,
  `ausbau_pruefung.gd` – Demo und Test der Ausbau-Stufen.
- `demo_gebaeude.gd` + `scenes/aufbau/demo_gebaeude.tscn` – Demo, Tasten 1–9 wechseln die Ansicht, Pfeil
  links/rechts blättert durch alle.
- Test: `godot --headless --audio-driver Dummy --path . res://tests/aufbau_gebaeude_test.tscn`
  (läuft in der CI-Reihe „aufbau“).
- Vorschaubilder: `… --screen 1 --resolution 1600x900 res://scenes/aufbau/demo_gebaeude.tscn -- --shots=<ordner>`
  (je Ansicht ein Bild) oder `-- --einzeln=<ordner> [--typen=kornspeicher,ziegelei]` (je Gebäude ein Bild).

Ein neues Gebäude: Funktion in einer der `g_*.gd` (zuerst `b.platz(breite, tiefe, höhe)`), Zeile in
`ARTEN` (mit `stufe`) und im `match` von `_bauen()`, dazu der Typ in einer Gruppe der Demo (`GRUPPEN`).
