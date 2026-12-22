# Inselvölker – Designkonzept v2 (16.12.2026)

Grundlage: Mattis' Wünsche vom 16.12. abends, SPEC.md, docs/stil.md, docs/credit_plan.md, Entwürfe `insel_im_wasser_entwurf0/1`. Einheiten: 1 E = Kantenlänge eines Sechseckfelds (wie im Code). Wo dieses Konzept von stil.md abweicht (Tisch → Wasser, Requisitenhöhe, Chip-Position), gilt v2; stil.md danach nachziehen.
Vorbilder (große Konsolen-Partyspiele, große 4X-Strategiespiele) dienen nur als Qualitätsmaßstab. Keine Namen, Logos, Figuren, Schriften, Melodien oder UI-Layouts von dort übernehmen.

## 1. Leitidee und Prinzipien

Ein handgemachtes Brettspiel, das im Meer schwimmt und zum Leben erwacht: Jedes Feld ist ein kleiner bemalter Hügel mit eigener Landschaft, auf dem sich etwas bewegt. Aus drei Metern Entfernung erkennt jeder sofort Landschaft, Zahl und Besitzer; aus der Nähe entdeckt man Details. Alles Drumherum (Menü, Beitritt, Ton) ist so schnell und selbstverständlich, dass vier Leute in unter 20 Sekunden spielen.

1. **Lesbar vor schön.** Silhouette, dann Farbe, dann Detail. Jede Information hat Form *und* Farbe.
2. **Brettspiel, nicht Landschaftssimulation.** Klare Sechsecke, sichtbare Plattenkanten, Fugen, Chips, Sockel. Natur sitzt *auf* den Platten.
3. **Leben in kleinen Dosen.** Viel bewegt sich leicht, nichts lenkt ab. Bewegung nie auf Zahlenchips oder Figuren.
4. **Sofortige Antwort.** Jede Eingabe hat innerhalb von 100 ms Bild und Ton.
5. **Ein Stil.** Comic: dunkle Kontur, 2–3 flache Lichtstufen, runde, leicht übertriebene Formen. Etwas mehr Detail als bisher, aber kein Realismus, nichts Blockiges.

## 2. Kamera und Brett

### Kamera
Stand `main`: `CAMERA_DIR (0, 14.6, 10.7)` = 53,8° Neigung, FOV 38°. Die Entwürfe im Wasser sind deutlich flacher (geschätzt 28–30°, Horizont sichtbar).

| Kamera | Neigung | CAMERA_DIR (normiert × Abstand) | FOV | Horizont |
| --- | --- | --- | --- | --- |
| **Spiel (neu)** | **62°** | `(0, 16.0, 8.5)` | **35°** | nie sichtbar, Wasser füllt das Bild |
| Menü-Hintergrund / Sieg | 38° (Entwurf + 30 %) | `(0, 11.1, 14.2)` | 40° | sichtbar, oberes Fünftel |

- 62° ist steiler als `main` und mehr als doppelt so steil wie der Entwurf; steiler als 66° nicht gehen, sonst verschwindet das Relief (Höhen wirken bei 62° noch mit 47 %).
- `fit_camera()` bleibt: Brett samt Häfen füllt den freien Bereich, Rand mindestens 4 % der Bildhöhe.
- Kein freies Drehen. Beim Feld-/Eckencursor höchstens 6 % Nachführen, 250 ms, ease-out.
- Offen für Mattis (1 Vergleichsbild 54°/62°/68° per Telegram, kostet keine Credits).

### Brett als Insel-Spielbrett im Wasser
- Aufbau von unten: Wasserfläche (y = 0) → dunkler Holzsockel in Brettform (`#5b3a22`, ragt 0,06 E aus dem Wasser, Fase) → Strandrand aus hellem „Karton“ (`#f0dfae`, Seite `#cfa96a`, 0,28 E breit, Oberkante 0,12 E) → Feldplatten.
- Der Tisch entfällt. Meerfelder als Platten entfallen; stattdessen ein Ring feiner Sechsecklinien im Wasser (Deckkraft 10 %, nach außen ausblendend, wie Entwurf 0) als Brett-Hinweis und Raster für die Häfen.
- **Feldplatte:** Sechseck, `TILE_SCALE 0.96` (Fuge 0,04 E, Fugenfarbe `#3b2718`), Seitenwand 0,22 E hoch in abgedunkelter Feldfarbe (× 0,6), Oberkante mit 0,03 E Fase.
- **Randzone (r > 0,82 vom Mittelpunkt, 1 = Ecke): immer flach auf 0,22 E.** Hier stehen Straßen, Siedlungen, Städte. Nichts ragt hinein.
- **Hügel:** innerhalb r ≤ 0,82 wölbt sich die Platte nach Höhenprofil (Tabelle unten). Mesh aus dem Code (Höhenfeld, 4 Ringe, ca. 150 Dreiecke je Feld), 2 Varianten je Landschaft (gespiegelt), keine Drehung.
- **Chip-Terrasse:** flacher Kreis Radius 0,30 E, Mittelpunkt 0,22 E vor der Feldmitte (zur Kamera, +Z), Höhe = Randhöhe + 0,04 E. Die Reliefmasse sitzt 0,20 E hinter der Mitte. So verdeckt nichts den Chip.

| Landschaft | Max. Geländehöhe über Rand | Max. Requisitenhöhe über Rand | Profil |
| --- | --- | --- | --- |
| Acker | ca. 0,13 | 0,45 (Mühle) | fast eben, leicht nach hinten ansteigend, flache Furchen |
| Wüste | ca. 0,14 | 0,30 | flache, weiche Dünenwellen |
| Weide | ca. 0,17 | 0,22 | sanft gewellt |
| Wald | ca. 0,23 | 0,55 (Tannen) | eine breite Kuppe, Bäume darauf |
| Hügel | ca. 0,28 | 0,40 | weiche Lehmkuppen |
| Gebirge | ca. 0,53 | 0,65 | zwei runde Kuppen mit Sattel, Schneekappe |

Stand Mattis 17.12.: keine Klippen, Sockelflanken oder Stufen. Jedes Feld wölbt sich sanft (Grundwölbung 0,11 E, `DOME_H`) und läuft weich zur flachen Randzone aus; Werte und Formen in `relief()` in `scripts/view/board_view.gd`, weich schattiert.

### Wasser (ein Shader, eine Fläche, 60 × 60 E)
- 3 flache Farbstufen: tief `#1f5f9e`, mittel `#2f78b8`, flach (bis 0,6 E um den Sockel) `#5fc3d6`. Schaumlinie `#f4fbff`, 0,05 E breit, direkt am Sockel, pulsiert 0,03 E mit Periode 3,5 s.
- Wellenkämme als kleine weiße Comic-Flecken (wie im Entwurf, aber 40 % weniger und kleiner), wandern 0,15 E/s nach Südost. Keine Spiegelung, keine Transparenz, kein Tiefenpuffer-Zugriff.
- Vertex-Wellen: Amplitude 0,015 E, Periode 4 s. Am Bildrand Vignette zum Tiefton (Deckkraft 25 %).

### Licht (später Nachmittag, warm)
- Sonne `#fff1dc`, Energie 1,15, Höhe 50°, von links hinten (`rotation_degrees (-50, -35, 0)`), 1 Schattenkaskade, Karte 2048, Schattenfarbe warm braunviolett (Schattenstufe = Farbe × `#8a6f7a`, nie Schwarz).
- Fülllicht `#c9dcff`, Energie 0,25, ohne Schatten. Umgebung `#ffe2c0`, Energie 0,40.
- Kein SSAO, kein Bloom, kein Nebel. Glühen nur für Auswahl.

### Kontur und Schattierung
- Konturfarbe `#2b1d12`. Breite (outline.gdshader `width`): Figuren 0,014, Requisiten 0,010, Feldplatten-Silhouette 0,016, Chips 0,008. Ziel: 2–3 px bei 1080p, 1,5–2 px bei 720p.
- Toon-Stufen: Figuren und Requisiten 3, Gelände 2. `shadow_floor` 0,50. Sättigung Gelände 1,0, Figuren 1,1 (Figuren müssen sich vom Gelände abheben).

## 3. Landschaften

Jede Landschaft hat **ein Leitmerkmal**, das aus TV-Entfernung allein reicht, plus das Rohstoffsymbol (`Res.icon`, 0,22 E) auf dem Chip. Requisiten stehen im hinteren und seitlichen Innenbereich (r ≤ 0,75), nie auf Terrasse oder Randzone. Farben: Grund / Licht / Schatten / Akzent.

| Landschaft | Silhouette (Leitmerkmal) | Requisiten | Was sich bewegt | Palette |
| --- | --- | --- | --- | --- |
| **Wald** → Holz | spitze Tannenzacken, dunkelste Fläche | 5–7 Tannen (2 Größen), 1 Laubbaum, Holzstapel mit Baumstumpf und Axt | Wipfel wiegen (Periode 3,2 s, Spitze 0,02 E); alle 20–30 s fliegt 1 Vogel auf | `#2e6b34` / `#4c9a47` / `#1f4a27` / Stamm `#7a4a2a` |
| **Weide** → Wolle | weiße Schaf-Tupfer auf hellstem Grün | 3 Schafe, Weidezaun-Stück mit Trog, Blumentupfer (Shader) | Schafe hüpfen einzeln (alle 4–9 s, Höhe 0,04 E, 0,3 s) und drehen sich um 20°; Gras schimmert in Wellen (Periode 5 s) | `#93c95a` / `#b8e07a` / `#6fa43f` / Wolle `#fbf6e8`, Blumen `#f2c94c` `#e8756a` |
| **Acker** → Getreide | Windmühle + gelbe Streifen | Windmühle, 2 Garben, Vogelscheuche | Mühlenflügel drehen (1 Umdrehung in 6 s); Ähren wogen als Welle über die Furchen (Periode 2,6 s, 0,015 E) | `#e3b93e` / `#f4d66a` / `#b98a26` / Furche `#9c6b2a` |
| **Hügel** → Lehm | rote Terrassen + rauchender Brennofen | Brennofen (Bienenkorbform), Ziegelstapel, Schubkarre | Rauch: 3 Comic-Wölkchen steigen (0,25 E in 4 s, blenden aus); Glut im Ofen pulsiert (Periode 1,8 s) | `#c4602f` / `#e08552` / `#8f3f1f` / Ziegel `#a8452a`, Rauch `#efe6d6` |
| **Gebirge** → Erz | höchster Zackengipfel mit Schneekappe | drei Felsgipfel mit Schneekappe (Code, Stand 17.12.: kein Stollen mehr), 2 kleine Erzkristalle | Kristalle blitzen einzeln (alle 3–6 s, 0,2 s); Lore ruckt 0,05 E vor und zurück (Periode 5 s); 1 Wolkenfetzen zieht am Gipfel | `#8a8f96` / `#b4bac2` / `#5c6068` / Schnee `#f4f7fa`, Erz `#5fb4c9` |
| **Wüste** → nichts | flach, sandfarben, Felsbogen | Felsbogen, Kaktusgruppe, kleine Oase mit Palme | Palme wiegt (Periode 4 s); Sandschleier wandert über die Dünen (Shader, Periode 7 s); selten rollt 1 Steppenläufer | `#dcc58e` / `#efdcab` / `#b89a62` / Fels `#b9774a`, Kaktus `#5f9a5a` |

Lesbarkeit: In einem Graustufen-Screenshot müssen alle sechs Landschaften an Silhouette und Helligkeit unterscheidbar bleiben (Helligkeitsreihenfolge: Wald < Gebirge < Hügel < Acker < Weide < Wüste; Hügel und Gebirge trennt die Form).

## 4. Lebendiges Brett – Liste und Budget

| Bewegung | Technik | Anzahl max. |
| --- | --- | --- |
| Bäume, Palme, Ähren, Gras, Fahnen, Segel | Vertex-Shader (Wind über Weltposition + `INSTANCE_CUSTOM`-Phase, Stärke über Vertex-Höhe) | unbegrenzt (0 CPU) |
| Wasser, Schaum, Sandschleier, Glut, Kristallblitz | Fragment-Shader mit `TIME` | – |
| Schafe, Lore, Mühlenflügel, Steppenläufer, Bauwagen-Wackler | Transform je Instanz, ein zentrales `_process` in `board_view.gd` | 24 |
| Rauch (Ofen, Bauwagen), Gipfelwolke | je 3 Billboard-Quads, Shader-animiert | 8 Quellen |
| Möwen (2–3, kreisen in 3 E Höhe, Radius 5 E, 25 s je Runde, Schatten auf dem Wasser) | 2 Dreiecke, Flügelschlag im Shader | 3 |
| Fischerboote (2, schaukeln ±4°, Periode 3 s, treiben 0,05 E/s auf fester Bahn außerhalb der Häfen) | Node3D | 2 |
| Hafenboote am Steg (schaukeln ±3°), Hafenfahnen | Shader | 9 |
| Sturm: Wolke wabert, Blitz alle 5–8 s, Regenstriche | Shader + 1 Tween | 1 |

Budget (Mobile-Renderer, Ziel 60 fps stabil auf Mittelklasse-PC bei 1080p, Messung mit 4 Spielern im Endspiel):
- Gleiche Requisiten immer als `MultiMeshInstance3D` (ein MultiMesh je Requisitentyp). Höchstens 120 Draw Calls, 300.000 Dreiecke im Bild.
- Requisit ≤ 1.500 Flächen (`face_limit`), Figur ≤ 1.500 (Stadt ≤ 3.000), Texturen ≤ 512 px, ein Material je Modell.
- Keine Skelette, kein `AnimationPlayer` je Objekt, keine Partikelsysteme, keine transparenten Flächen außer Rauch-Quads, Schatten und Auswahl-Ring.
- Höchstens 40 per CPU bewegte Objekte gleichzeitig. Option „Bewegung reduzieren“ schaltet alles außer Wasser ab.
- Während einer Eingabeaufforderung (Bauplatz wählen, Sturm versetzen) Ambient-Bewegung auf 50 % Amplitude.

## 5. Figuren, Chips, Sturm, Häfen, Würfel

| Element | Größe | Regeln |
| --- | --- | --- |
| Siedlung | Breite 0,43 E (wie jetzt 0,27 × 1,6), Höhe ≤ 0,45 | Volksfarbe auf ≥ 50 % der sichtbaren Fläche (Dach + Fahne). Volksmerkmal laut Storyboard 2b bleibt. |
| Stadt | Breite 0,72 E, Höhe ≤ 0,80 | Mindestens 1,6-fache Höhe der Siedlung, eigene Silhouette (Waldläufer: Haus mit schmalerem Obergeschoss + frei stehender Jagdsitz auf eigenen Beinen; Handelsliga braune Dächer; Bergvolk Fels + roter Turm; Seefahrerbund Mast + blaues Segel). |
| Straße | 0,62 × 0,20 E, Höhe 0,06 | durchgehend Volksfarbe mit dunkler Kontur, kein Muster |
| Sockel-Schatten | – | Unter jeder Figur ein dunkler Kreis (Deckkraft 35 %), damit sie „gesetzt“ wirkt |
| Zahlenchip | Ø 0,52 E, Dicke 0,04 | Pergament `#f1e4c6`, Rand Tinte. Ziffer ≥ 28 px bei 1080p / ≥ 19 px bei 720p, Alegreya fett. 6 und 8 rot `#b3261e` und 15 % größer. Wahrscheinlichkeitspunkte darunter. Rohstoffsymbol 0,22 E oben am Chip. Chip liegt flach, wird nie verdeckt. |
| Sturm | Wolke 0,70 E breit, schwebt 0,60 E über der Terrasse | dunkelgrau `#4a4750`, Blitz `#ffd84a`. Feld darunter 40 % entsättigt, Chip 50 % abgedunkelt, Regenstriche. Versetzen: Bogenflug 500 ms. |
| Hafen | Steg 0,60 × 0,22 E + Boot 0,35 E | Schild als Holztafel, immer zur Kamera gedreht, **gleiche Bildschirmgröße an allen 9 Häfen**: „2:1“ + Rohstoffsymbol oder „3:1 ?“, Schrift ≥ 26 px bei 1080p. Zwei Pfähle zeigen auf die beiden Ecken. |
| Würfel | Kante 96 px bei 1080p (64 px bei 720p), elfenbein, runde Ecken, Tinte-Augen | Interaktiver Wurf: Zu Zugbeginn schweben beide Würfel groß in der Bildmitte und wackeln, darunter „A: Würfeln“ (Tastatur: Leertaste/Enter). Der aktive Spieler würfelt mit A oder durch Schütteln des Controllers (Bewegungssensor, Schwelle `dice.shake_g`); KI-Plätze nach `dice.ai_delay`. Die Würfel fliegen in 1,25 s aufs Brett (Fall, zwei Abpraller, Ausrollen, Klang bei jedem Aufprall) und zeigen die Augen aus der Spiellogik. Danach keine große Summen-Tafel: die Augen stehen sofort klein in der Würfelanzeige oben rechts (bei 7 rote Summe und Donner), nach einer kurzen Pause leuchten die getroffenen Felder. |

Rückmeldung:
- **Cursor:** goldener Ring `#e9c46a`, pulsiert (Skala 1,0–1,12, Periode 0,8 s), dazu Pfeil in Volksfarbe und Volksform (Kreis, Dreieck, Raute, Quadrat).
- **Erlaubte Bauplätze:** helle Pergament-Punkte (Ecke) bzw. Striche (Kante), Deckkraft 80 %, leichtes Atmen. Nicht erlaubte gar nicht anzeigen.
- **Bauen:** Figur fällt aus 0,5 E, staucht kurz (Skala Y 0,85 → 1,0 in 180 ms), Staubring, Ton.
- **Ertrag:** Felder mit der gewürfelten Zahl heben sich 0,06 E für 400 ms, Chip blitzt gold, Rohstoffsymbole fliegen in 450 ms zur Spielertafel (nur Anzahl sichtbar).
- Farbe ist nie alleiniger Träger: Volk immer Farbe + Form + Wappen.

## 6. Oberfläche

### Bildschirme (so wenige wie möglich)
1. **Titel/Hauptmenü** (ein Bildschirm): Schriftzug, darunter 3 Knöpfe: **Spielen**, **Anleitung**, **Optionen**. Beenden nur unter Optionen. Fokus steht auf „Spielen“.
2. **Lobby** (Beitritt + Volk + Bereit auf einem Bildschirm).
3. **Spiel** mit Überlagerungen: Zugwechsel, Handel, Pause, Optionen, Sieg.

Hintergrund in Menü und Lobby: die echte Insel im Wasser mit Menü-Kamera (38°), langsam kreisend (1 Umdrehung in 120 s), unscharf, mit Abdunklung `#24170f` 35 %. Umsetzung: Brett in `SubViewport` mit Viertelauflösung (480 × 270) rendern und mit 9-Punkt-Weichzeichner hochskalieren; Ersatz bei Problemen: Standbild. Beim Spielstart wird die Unschärfe in 600 ms scharf und die Kamera fährt in die Spielposition (kein Schnitt).

### Bausteine
- **Holzrahmen:** 9-Slice, Rahmen `#5a3d26`, innen `#3b2718`, Rand `#8a6a3f` 3 px, Eckbeschläge messingfarben `#b08d4a`, Ecken 10 px Radius, Schlagschatten 0/6/0 px `#000000` 40 %. Textfelder Pergament `#f1e4c6`.
- **Knopf** (Höhe 84 px bei 1080p / 56 px bei 720p, Mindestbreite 360/240 px):

| Zustand | Aussehen | Zeit | Ton |
| --- | --- | --- | --- |
| Normal | Holz `#3b2718`, Text Pergament | – | – |
| Fokus | Rand Gold `#e9c46a` 4 px, Skala 1,06, Volksform links als Zeiger | 90 ms ease-out | `ui_move` (Holz-Klick, Tonhöhe ±3 % zufällig) |
| Gedrückt | Skala 0,96, 2 px nach unten, dunkler | 60 ms | `ui_confirm` (voller Holzschlag) |
| Losgelassen | federt auf 1,0 | 120 ms | – |
| Gesperrt | Deckkraft 45 %, kein Rand | – | bei Druck `trade_no` leise + 3 px Wackeln (150 ms) |
| Zurück | – | – | `ui_back` (tieferer Klick) |

- **Übergänge:** Bildschirmwechsel 220 ms (Tafel schiebt 40 px + Einblenden), Überlagerung auf/zu 160/120 ms, Eingaben werden nie blockiert (Puffer). Eingabe → sichtbare Reaktion ≤ 100 ms. Gehaltene Richtung: Wiederholung nach 350 ms, dann alle 110 ms.
- **Schrift:** Überschriften Cinzel Decorative Bold, alles andere Alegreya. Größen bei 1080p / 720p: Titel 96/64, Überschrift 48/32, Knopf 36/26, Text 30/22, klein 26/20. Nichts unter 26/20. Text Pergament auf Holz oder Tinte auf Pergament, Kontrast ≥ 7:1.
- **Farb-Token** (in `ui_theme.gd`): `holz_dunkel #24170f`, `holz #3b2718`, `holz_hell #5a3d26`, `rand #8a6a3f`, `messing #b08d4a`, `pergament #f1e4c6`, `pergament_matt #cdb991`, `gold #e9c46a`, `tinte #1b120b`, `warnung #b3261e`, `ok #5f9a3a`, Volksfarben aus `balance.json`.
- Sicherer Rand: 5 % je Seite (96/54 px bei 1080p, 64/36 px bei 720p).

### Controller-Beitritt (Lobby)
- 4 Plätze nebeneinander als Holztafeln. Leerer Platz: „Beliebige Taste drücken“, sanft pulsierend.
- **Jede Taste eines noch nicht zugeordneten Geräts belegt sofort den nächsten freien Platz** (≤ 100 ms, Ton `join` in aufsteigender Tonhöhe je Platz, Tafel springt auf, Gerät vibriert 80 ms, falls möglich). Ausnahme: „Zurück“ verlässt.
- **Typ sofort erkennen** über `Input.get_joy_name()`/`get_joy_info()` beim Verbinden, nicht erst beim Drücken:

| Erkannt als | Kennzeichen im Namen | Anzeige |
| --- | --- | --- |
| Einzelner Joy-Con links / rechts (quer) | „Joy-Con (L)“ / „(R)“ | Umriss quer, Layout „quer“ |
| Joy-Con-Paar | „Joy-Con (L/R)“, „Combined“ | Umriss Paar |
| Pro-Controller | „Pro Controller“ | Umriss Gamepad, Tastenlage Nintendo |
| Xbox | „Xbox“, „XInput“ | Umriss Gamepad, A unten |
| PlayStation | „PS4“, „PS5“, „DualSense“, „DualShock“ | Umriss Gamepad, Symboltasten |
| Tastatur | Gerät −1 | Tastatur-Symbol |
| Unbekannt | sonst | neutrales Gamepad, Tasten nach Lage |

- Tastenhinweise im ganzen Spiel **nach Lage** (kleines Rautenbild mit hervorgehobener Taste: unten = Bestätigen, rechts = Zurück bei quer gehaltenem Joy-Con entsprechend gedreht), damit kein Gerät falsch beschriftet wird. Eigene neutrale Umrisse zeichnen, keine Herstellerlogos.
- Nach dem Beitritt direkt auf der eigenen Tafel: Volk mit links/rechts wählen (Wappen, Farbe, Form, 1 Zeile Spielweise), vergebene Völker ausgegraut, Bestätigen = „Bereit“ (Haken, Ton). Zurück = Bereit lösen, nochmal Zurück = Platz verlassen.
- Alle Beigetretenen bereit und mindestens 2 (laut SPEC 3) Spieler: Balken „Los geht's“ füllt sich in 1,5 s, jede Taste „Zurück“ bricht ab. Ziel: 4 Spieler vom Titel bis zum ersten Zug in ≤ 20 s, kein einziger Textdialog.
- Gerät getrennt: Tafel grau „Verbindung verloren – beliebige Taste an neuem Gerät“, Spiel pausiert.

### HUD im Spiel (1920 × 1080; 1280 × 720 = alles × 0,667, Schrift laut Tabelle oben)
- **Oben, Höhe 88 px:** 4 Spielertafeln je 380 px, mittig verteilt: Wappen (Form + Farbe), Volksname, Siegpunkte groß, Kartenzahl Rohstoffe/Entwicklung, Marker für Längsten Handelsweg und Stärkste Wache. Aktiver Spieler: Tafel 12 % größer, Goldrand, hängt 8 px tiefer.
- **Unten, Höhe 150 px**, drei Blöcke:
  - links (540 px): Handkarten des aktiven Spielers, 5 Rohstoffsymbole mit Anzahl (Ziffer 36 px), darunter Entwicklungskarten klein;
  - Mitte (860 px): **Aktionsleiste** mit 7 gleich großen Holzknöpfen (112 × 112 px, Abstand 10 px): Straße · Siedlung · Stadt · Karte kaufen · Karte ausspielen · Handeln · Volksfähigkeit; je Symbol 56 px, darunter Kosten als Mini-Symbole (20 px), nicht bezahlbar = gesperrt; Fähigkeit zeigt Abklingzeit als Zahl. Das klassische Spiel behält diese Symbolknöpfe; nur das Archipel hat Bildkacheln (Mattis 20.12.2026, gewollter Unterschied, nicht angleichen);
  - rechts (300 px): Würfelergebnis und großer Knopf **Zug beenden** (Gold, 260 × 84 px).
- Mitte frei fürs Brett: `fit_margins` = (64, 140, 64, 200).
- Eine Hinweiszeile über der Aktionsleiste (Pergamentband, 30 px Schrift): sagt immer, was jetzt zu tun ist, mit Tastenbild.
- 720p: Aktionsknöpfe 76 × 76 px, Kosten-Symbole 16 px, Hinweiszeile 22 px.

## 7. Ton

Musik über Higgsfield (ElevenLabs Music, ca. 17 Credits je Stück, instrumental, nahtlos loopbar, −16 LUFS, kein Gesang, keine bekannten Melodien). Gemeinsames Hauptmotiv (5 Töne, aufsteigend, in D-Dur) in allen Stücken wiederverwenden. Im Spiel wechseln die Stücke mit 2 s Überblendung.

| # | Stück | Einsatz | Tempo | Länge | Brief |
| --- | --- | --- | --- | --- | --- |
| 1 | „Aufbruch“ | Titel, Lobby | 84 BPM | 1:45 | Warm, erwartungsvoll, leicht episch. Solo-Laute stellt das Motiv vor, dann Streicher, Holzflöte, leise Rahmentrommel; baut in 3 Wellen auf, endet offen auf dem Anfangsakkord. |
| 2 | „Erste Siedler“ | Aufbau und frühes Spiel (bis 4 Siegpunkte beim Führenden) | 92 BPM | 2:15 | Gemütlich, hell, ländlich. Laute, Harfe, Blockflöte, Pizzicato, Schellenkranz. Wenig Bass, viel Luft; Motiv nur angedeutet. |
| 3 | „Blühende Insel“ | Mittelspiel (5–7 Siegpunkte) | 100 BPM | 2:30 | Dasselbe Motiv voller: Streicherensemble, Hörner weich, Hackbrett, Handtrommeln. Stetig vorwärts, zuversichtlich, kleine Steigerung alle 16 Takte. |
| 4 | „Um die Krone“ | Endspiel (ab 8 Siegpunkten) | 112 BPM | 2:00 | Spannung und Größe: Pauken, tiefe Streicher ostinato, Blech trägt das Motiv, wortloser Chor als Fläche. Dringlich, nicht düster. |
| 5 | „Sturm zieht auf“ | 8 s Einwurf bei der 7 | frei | 0:08 | Tiefes Grollen, Becken-Crescendo, 2 Paukenschläge. Kein Loop. |
| 6 | „Sieg“ | Siegbildschirm | 96 BPM | 0:20 Fanfare + 1:00 Loop | Motiv als Fanfare mit Blech und Glocken, danach ruhiger, festlicher Loop mit Laute und Streichern. |

Soundeffekte (CC0, z. B. Kenney, freesound mit CC0-Filter; Lizenz in `assets/sfx/LICENSES.md`). Charakter: Holz, Pergament, Stoff, Stein, kleine Glocke; kurz, trocken, natürlich. Jeder Effekt ≤ 1,2 s (außer Sieg), 3 Tonhöhen-Varianten per Zufall ±4 %.

| Datei | Charakter |
| --- | --- |
| `ui_move` / `ui_confirm` / `ui_back` | leichter Holz-Tick / voller Holzschlag mit kurzem Nachklang / tieferer, dumpfer Tick |
| `join` | Holzschlag + kleine Glocke, je Platz einen Ton höher (Motiv-Töne 1–4) |
| `ready` (neu) | Siegelstempel auf Pergament |
| `dice` | zwei Holzwürfel auf Holz, 0,7 s |
| `build_road` / `build_settlement` / `build_city` | Brett einlegen / Hammer 2× + Holz setzen / Steine setzen + kurzer Glockenton |
| `card_gain` / `card_draw` / `card_discard` | Papier-Schnipp, weich / Karte vom Stapel / Karte wischt weg |
| `yield` (neu) | je Rohstoff ein kurzer Klang: Axt, Ziegel-Klack, Schaf-Blöken leise, Sense, Spitzhacke |
| `trade_ok` / `trade_no` | Münzbeutel / stumpfes Holz-Klopfen |
| `steal` / `storm` | Stoff-Wisch / Donner mit Regen, 1,5 s |
| `ability_<id>` / `bonus` | je Volksfähigkeit ein eigener Ton: Marktglocke mit Münzen, Hacke im Stollen, Schritte im Laub, Welle mit fernem Horn / Glockenspiel aufwärts |
| `turn` (neu) | weicher Gong + Pergament, beim Zugwechsel |
| `win` | Fanfaren-Anschlag (leitet in Stück 6) |
| Atmosphäre (neu, Loop, −28 LUFS) | Meeresrauschen, Möwen vereinzelt; im Menü 50 % leiser |

## 8. Osterei Bauwagen

- Aussehen (22.12., nach Mattis' Foto, im Code gebaut: `scripts/view/bauwagen_mesh.gd`, kein Modell, keine Credits): Kasten aus senkrechten, leicht verwitterten weißen Brettern mit dunkleren Streifen unten, flach gewölbtes blaugraues Dach mit abblätternder Farbe (helle und rostbraune Flecken), rot-weiße Warnstreifen an beiden Kanten der Längsseite, links ein waagerechtes Fenster, in der Mitte ein großes Wandfeld (Doppeltür), rechts eine schmale Brettertür unter einem Fenster, Ofenrohr an der Stirnseite mit Kappe (raucht), flaches Fahrgestell mit kleinen Rädern (graue Felge), rote Deichsel mit Stützfuß. **Kein Logo, kein Schriftzug, kein Kennzeichen.** Bilder: `tools/bauwagen_shot.tscn`.
- Größe: Länge 0,34 E, Breite 0,16 E, Höhe 0,24 E (kleiner als eine Siedlung), ≤ 1.200 Flächen, Kontur 0,010.
- Regel: genau **ein** Wald-Feld je Partie, Auswahl über den Partie-Zufall (Seed), also bei jedem Spiel woanders. Ersetzt dort den Holzstapel. Position im Innenbereich hinten seitlich: r ≤ 0,62, mindestens 0,30 E von jeder Ecke, 0,22 E von jeder Kante und 0,35 E von der Chip-Mitte; steht auf einer kleinen Lichtung (0,2 E Kreis ohne Bäume), um 15–35° gedreht.
- Blockiert nichts, keine Spielwirkung, kein Hinweis im Tutorial. Leben: Fenster leuchtet warm `#ffd27a`, Ofenrohr raucht (1 Wölkchen alle 3 s), alle 20–40 s kurzer Wackler (±2°, 300 ms). Sturm auf dem Feld: Fenster aus.
- Test: 1.000 erzeugte Bretter → jedes hat genau 1 Bauwagen auf einem Wald; er überlappt keine Ecke, Kante oder Chip.

## 9. Assets heute Nacht (Higgsfield)

Stand: 191 von 1.000 verbraucht. Heute 400–500 → danach höchstens ca. 690 (Meldung bei 800). Preise: Konzeptbild 1 Credit, Bild → 3D (Tripo H3.1, `face_limit` 1.500, PBR aus) 9 Credits, Musik ca. 17. **Jede Generierung weiter nur nach Storyboard per Telegram und Mattis' ausdrücklichem OK** (ein Storyboard je Paket, Bildtafel im Spielstil mit Brett-Ausschnitt). Höchstens 4 Versuche je Asset. Reihenfolge weicht bewusst vom Credit-Plan ab (Feld-Requisiten vor Deko), weil Mattis' Wunsch Nr. 1 die Felder sind.

| Prio | Paket | Inhalt | Art | Credits (mit ca. 40 % Neuversuchen) |
| --- | --- | --- | --- | --- |
| 1 | Zielbild | 1 Bild „Brett im Wasser, 62°“ als Stilanker für alle weiteren Prompts (2 Varianten) | nur Bild | 2–4 |
| 2 | Feld-Requisiten A (Leitmerkmale) | Tanne groß, Schaf, Windmühle (ohne Flügel), Brennofen, Mineneingang mit Lore, Felsbogen | Bild → 3D | 60–85 |
| 3 | Bauwagen | 1 Stück | Bild → 3D | 10–20 |
| 4 | Feld-Requisiten B | Tanne klein, Laubbaum, Holzstapel mit Stumpf, Zaun mit Trog, Garbe, Vogelscheuche, Ziegelstapel mit Schubkarre, Erzkristalle, Kaktusgruppe, Oase mit Palme | Bild → 3D | 100–140 |
| 5 | Objekte | Sturmwolke, Hafensteg mit Boot, Fischerboot, Leuchtturm-Felsen (1 Stück, steht frei im Wasser) | Bild → 3D | 40–60 |
| 6 | UI-Bilder | Titel-Schriftzugtafel (ohne Text, Text kommt aus der Schrift), 4 Wappen, Holz- und Pergament-Kachel 512 px, 7 Aktionssymbole als ein Bogen | nur Bild | 12–20 |
| 7 | Musik Kern | Stücke 1, 2, 3 | Audio | 51–70 |
| 8 | Musik Zusatz | Stücke 4, 6 (5 nur bei Restbudget; sonst aus CC0-Donner) | Audio | 34–50 |
| | **Summe** | | | **ca. 310–450**, Rest als Reserve |

Bildprompt-Rahmen für 2–5 (bewährt, ergänzt): „Simple cartoon-style prop for a cozy medieval board game, toon shading, bold dark outlines, bright flat colours, slightly exaggerated chunky proportions, few details, single object, three-quarter view from above, plain light cream background, no text, no logo, no base plate“.

**Im Code statt generiert (0 Credits):** Feldplatten mit Hügelprofil, Sockel, Strandrand, Wasser-Shader, Sechseck-Raster im Wasser, Zahlenchips, Würfel, Mühlenflügel (4 Quads, drehbar), Rauch-Quads, Möwen, Blumen/Furchen/Risse (terrain.gdshader), Wind-Shader, Schaf-Hüpfer, Auswahl-Ringe, Hafenschilder, 9-Slice-Rahmen, Unschärfe-Hintergrund, Controller-Umrisse und Tastenbilder (SVG), alle Übergänge.

## 10. Prüfliste für Screenshots

1. Wasser rundum, kein Tisch, kein Horizont im Spiel; Kameraneigung 62° ± 2°.
2. Jede Landschaft ist in einem auf 480 × 270 verkleinerten **Graustufen**-Screenshot erkennbar.
3. Felder sind sichtbar gewölbt; Höhenreihenfolge Wüste < Acker < Weide < Wald < Hügel < Gebirge stimmt.
4. Alle 18 Zahlenchips vollständig sichtbar, keine Requisite, Figur oder Wolke verdeckt eine Ziffer (außer Sturm, gewollt abgedunkelt).
5. Ziffern ≥ 28 px (1080p) / ≥ 19 px (720p); kein UI-Text unter 26/20 px.
6. Randzone jedes Felds flach und frei: Straßen und Gebäude stehen gerade, nichts durchdringt sich.
7. Figuren aller 4 Völker auf jedem Untergrund an Farbe **und** Form unterscheidbar; Stadt klar größer als Siedlung.
8. Kontur überall vorhanden, 2–3 px, eine Konturfarbe; keine glänzenden oder verlaufenden Flächen außer Wasser.
9. In 5 s Video bewegt sich auf jedem Landschaftstyp etwas, aber nichts auf Chips und Figuren.
10. Genau ein Bauwagen, auf einem Wald, ohne Logo/Text, überlappt nichts.
11. Alle 9 Hafenschilder gleich groß und lesbar; Rohstoff als Symbol.
12. HUD: Aktionsleiste unten mit 7 Aktionen + Zug beenden, aktiver Spieler eindeutig, Brett nirgends vom HUD verdeckt, 5 % sicherer Rand frei.
13. Menü: Holzrahmen, unscharfe Insel im Wasser dahinter, höchstens 3 Knöpfe, Fokus sofort sichtbar.
14. Lobby: Platz belegt ≤ 100 ms nach Tastendruck, richtiger Gerätetyp angezeigt, 4 Spieler in ≤ 20 s im Spiel (mit Stoppuhr prüfen).
15. Leistung: 60 fps stabil bei 1080p im Endspiel mit 4 Spielern, ≤ 120 Draw Calls, alle Texturen ≤ 512 px.

## Offene Punkte für den Koordinator
- Kameraneigung: Vergleichsbild 54°/62°/68° an Mattis (Entscheidung, keine Credits).
- SPEC.md nennt Tisch, „A drücken“ und 3–4 Spieler; Mattis' neue Wünsche (Wasser, beliebige Taste, 2–4) dort nachtragen lassen.
- docs/stil.md nach Freigabe anpassen: Tisch entfällt, Requisitenhöhen und Chip-Terrasse laut Abschnitt 2, Licht „später Nachmittag“.
