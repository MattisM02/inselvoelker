# Aufbau NEU: Musik und Wunschliste für Töne

## Musik (eingebaut)

Im Dorf laufen nur die freigegebenen Aufbau-Stücke (`assets/music/` 10, 11, 12, 14) über das bestehende Musiksystem
(`scripts/autoload/audio.gd`: sanftes Einblenden, Ausklang, ruhige Pausen, nie zweimal dasselbe hintereinander).

| Anlass | Wann | Stücke (Erkennungsstück zuerst) |
| --- | --- | --- |
| `dorf` | frisches Dorf, bis vier fertige Gebäude | 10 Morgennebel, 11 Fischerboote |
| `dorf_markt` | ab fünf fertigen Gebäuden | 12 Markttag, 11 Fischerboote, 10 Morgennebel |
| `dorf_wehr` | sobald es Wächter gibt | 14 Wettstreit der Völker, 12 Markttag, 11 Fischerboote |

Zwischen `dorf` und `dorf_markt` läuft das Stück zu Ende, erst das nächste kommt aus der neuen Auswahl. Der erste
Wächter blendet in 4 s zum Wettstreit über. Welcher Anlass gilt, entscheidet `d_screen.gd` (`music_mood()`).

## Töne: Stand

- **System steht** (`scripts/dorf/ton/`, Einbau: `scripts/dorf/ton/LIESMICH.md`): Das Dorf meldet 27 Ereignisse an
  einen Ton-Bus. Bis zur Freigabe spielt er leise **Platzhalter aus dem Code** (kurze Pieptöne und Klopfer, klar
  kein fertiger Klang). Legt man später eine Datei mit dem passenden Namen nach `assets/sfx/dorf/`, ersetzt sie
  ihren Platzhalter von selbst.
- **Noch nichts erzeugt, keine Credits verbraucht.** Diese Liste ist die Vorlage für Mattis' Freigabe. Erzeugt wird
  erst nach Storyboard und OK je Paket.
- **Geräusche aus dem Code (ohne Credits, seit dieser Runde):** Für alles, was keine Stimme ist, baut `scripts/dorf/ton/ton_geraeusche.gd`
  einen Klang aus einem Rezept – Axt, Spitzhacke, Spaten, Sichel, Schere, Hammer, Amboss, Schritte, fallender Baum, Gebäude-Glocke,
  Horn, Donner, Schaf, Tor, Markt. **Je Volk anders** (Tonlage, Metall, Rauheit, Nachklang, Dumpfheit; Bergvolk Stein und Eisen,
  Handelsliga Fachwerk, Waldläufer Holz, Seefahrerbund Planken). Eine Datei in `assets/sounds/aufbau/geraeusche/` ersetzt den Klang.
- **Stimmen:** Nur echte Aufnahmen, von Mattis und Freunden – Liste und Namen in `docs/aufbau_stimmen_aufnahme.md`, Ordner
  `assets/sounds/aufbau/stimmen/<volk>/`. Bis sie da sind, bleibt der leise Platzhalter.
- **Atmosphäre (`dorf_atmo.gd`):** Weit herausgezoomt werden Bodengeräusche leiser (bis −18 dB) und dumpfer (Tiefpass bis 1,4 kHz); dafür
  kommt leiser Wind (nah kaum hörbar, oben −23 dB), ganz selten ein Falkenruf. Tags Vögel (am dichtesten im Wald), abends Grillen
  (Wiese, Kornaue, Heide), bei Regen Regenrauschen, bei Sturm mehr Wind. Alles aus dem Code, nichts aufdringlich.
- Bis dahin leiht sich das Dorf weiter die Töne der Oberfläche (Wählen, Zurück, Setzen, Abgelehnt, Glocke bei „fertig“).

## Ton-Wunschliste (Freigabe-Vorlage)

Leitbild: wenige, sofort erkennbare Töne. Jede Auswahl antwortet, jede Arbeit hat ihren Schlag, jedes fertige
Gebäude seinen Moment. Warm, hölzern, mittelalterlich-gemütlich; nichts Schrilles, kein Hall wie in einer Halle.
Die Beispiele („ikonisch wie …“) beschreiben nur das Gefühl – alle Töne werden eigene.

Spalten: **Art** = Stimme oder Geräusch · **Je Volk** = vier eigene Fassungen (Bergvolk tief und knapp, Handelsliga
freundlich und flink, Waldläufer leise und hell, Seefahrerbund rau und laut) · **Stück** = Zahl der Aufnahmen.

### Paket A – Stimmen: Bewohner und Einheiten (das Herzstück)

| Nr | Ton | Auslöser (Ereignis) | Stimmung | Länge | Ikonisch wie … | Art | Je Volk | Stück |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | Bewohner angewählt | `bewohner_gewaehlt` | fragend, wach: „Hm?“ / „Ja?“ | 0,4–0,7 s | das kurze „Ja?“ eines Dorfbewohners in alten Aufbau-Strategiespielen | Stimme | ja | 3 je Volk = 12 |
| A2 | Bewohner bekommt Auftrag | `befehl_bestaetigt` | zustimmend, tatkräftig: „Mh-hm!“ / „Wird gemacht!“ | 0,5–0,8 s | das Nicken eines Arbeiters, der schon losläuft | Stimme | ja | 3 je Volk = 12 |
| A3 | Bewohner zurückgerufen | `befehl_zurueck` | kurz, gelassen: „Oh.“ / „Na gut.“ | 0,4 s | Werkzeug wird geschultert | Stimme | ja | 1 je Volk = 4 |
| A4 | Wächter angewählt | `einheit_gewaehlt` | fest, knapp: „Ha!“ mit leisem Klirren | 0,5–0,8 s | das „Zu Befehl!“ einer Wache – ein Wort, Haltung | Stimme + Geräusch | ja | 3 je Volk = 12 |
| A5 | Neuer Bewohner bestellt | `ausbildung_start` (Bewohner) | einladend: Tür öffnet sich, kleines Glöckchen | 0,8 s | die Ladenglocke beim Eintreten | Geräusch | nein | 1 |
| A6 | Neuer Bewohner ist da | `ausbildung_fertig` (Bewohner) | fröhlich: Tür, kurzer Ruf „Hejo!“ | 0,8–1,2 s | der Gruß eines neuen Nachbarn | Stimme + Geräusch | ja | 1 je Volk = 4 |
| A7 | Wächter-Ausbildung beginnt | `ausbildung_start` (Wächter) | entschlossen: Speer wird gegriffen, Riemen zieht fest | 0,8 s | Rüstung anlegen vor dem Dienst | Geräusch | nein | 1 |
| A8 | Wächter fertig ausgebildet | `ausbildung_fertig` (Wächter) | stolz: Speer auf Schild, kurzer Ruf | 1,0 s | der Appell – „Bereit!“ | Stimme + Geräusch | ja | 1 je Volk = 4 |
| A9 | Gebäude angewählt | `gebaeude_gewaehlt` | ruhig: ein Holzklopfer | 0,3 s | Klopfen an eine Tür | Geräusch | nein | 1 (später je Gebäude: Amboss, Schaf, Mühlrad …) |
| A10 | Geht hier nicht | `befehl_abgelehnt` | weich, nicht tadelnd | 0,3 s | bleibt vorerst der Ton der Oberfläche | Geräusch | nein | 0 |

51 Aufnahmen. Vorschlag: zuerst **nur ein Volk als Probe** (A1, A2, A4 = 9 Aufnahmen), anhören, dann die anderen drei.

### Paket B – Abbau und Bau

| Nr | Ton | Auslöser (Ereignis) | Stimmung | Länge | Ikonisch wie … | Art | Je Volk | Stück |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| B1 | Axthieb in Holz | `abbau_treffer` (Holz), bildgenau auf den Schlag | trocken, satt | 0,3 s | das „Tock“ aus dem Wald, das man von weitem erkennt | Geräusch | nein | 3 |
| B2 | Baum knarrt und fällt; Fels bricht | `quelle_erschoepft` | schwer, zwei Teile: Knarren, Aufschlag | 1,5–2 s | der fallende Baum, bei dem man kurz hinsieht | Geräusch | nein | 2 |
| B3 | Hacke auf Stein und Erz, Splitter | `abbau_treffer` (Stein) | hell, hart | 0,3 s | das „Tink“ im Steinbruch | Geräusch | nein | 3 |
| B4 | Spaten sticht in Lehm, Lehmwurf | `abbau_treffer` (Lehm) | dumpf, feucht | 0,4 s | nasser Boden unter dem Spaten | Geräusch | nein | 2 |
| B5 | Sichel durch Halme | `abbau_treffer` (Getreide) | leise, rauschend | 0,4 s | ein Schnitt durchs Kornfeld | Geräusch | nein | 2 |
| B6 | Schere am Schaf | `abbau_treffer` (Wolle) | flink, klein | 0,2 s | Schnipp-Schnapp | Geräusch | nein | 2 |
| B7 | Last ablegen im Lager | `last_abgelegt` (Holz, Stein, Sack) | zufrieden, kurz | 0,4 s | Holzscheit auf den Stapel | Geräusch | nein | 3 |
| B8 | Schritte auf Gras und Pflaster | `schritt` | sehr leise, nur nah an der Kamera | 0,15 s | – | Geräusch | nein | 4 |
| B9 | Hammer auf Holz | `bau_treffer`, bildgenau | zwei Stärken (der zweite Schlag leichter) | 0,25 s | Zimmerleute auf der Baustelle | Geräusch | nein | 3 |
| B10 | Bauplatz abgesteckt | `bau_gesetzt` | bestimmt: Pflock in die Erde | 0,4 s | der erste Pflock | Geräusch | nein | 1 |
| B11 | Gebäude fertig | `gebaeude_fertig` | festlich, warm: Richtfest-Glocke, Holz setzt sich | 1,2–1,5 s | der Moment, auf den man gewartet hat – ersetzt die geliehene Glocke | Geräusch | nein | 1 |
| B12 | Bau abgebrochen | `bau_abgebrochen` | nüchtern: Bretter fallen | 0,6 s | – | Geräusch | nein | 1 |
| B13 | Weg legen | `weg_gelegt` | Stein auf Stein, beim Ziehen eine kleine Folge | 0,2 s | Pflastern | Geräusch | nein | 2 |
| B14 | Zaun, Mauer, Schmuck setzen | `schmuck_gesetzt` | Pfahl in die Erde; Stein setzt auf | 0,3 s | – | Geräusch | nein | 2 |
| B15 | Abräumen | `abgeraeumt` | kurzes Poltern | 0,4 s | – | Geräusch | nein | 1 |

32 Aufnahmen.

### Paket C – Wehr und Kampf (Kampf erst nach Mattis' Entscheidung)

| Nr | Ton | Auslöser (Ereignis) | Stimmung | Länge | Ikonisch wie … | Art | Je Volk | Stück |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| C1 | Waffe fertig geschmiedet | `waffe_fertig` | hell, klar: ein Schlag auf den Amboss, Zischen | 0,8 s | der Amboss, den man durchs ganze Dorf hört | Geräusch | nein | 1 |
| C2 | Banner gesetzt | `banner_gesetzt` | Signal: kurzes Horn | 1,0–1,5 s | das Horn, das ein Volk erkennbar macht (Bergvolk tiefes Horn, Handelsliga Schelle, Waldläufer Holzflöte, Seefahrerbund Muschelhorn) | Geräusch | ja | 4 |
| C3 | Üben an der Kaserne | `kampf` (Schild) | dumpf, rhythmisch: Speer auf Schild | 0,3 s | Exerzieren | Geräusch | nein | 2 |
| C4 | Treffer im Kampf | `kampf` (Treffer) | hart, aber nicht blutig | 0,3 s | Holz auf Eisen | Geräusch | nein | 3 |
| C5 | Kämpfer fällt | `kampf` (Fall) | kurz, ohne Schrei: Rüstung fällt ins Gras | 0,6 s | – | Geräusch | nein | 1 |
| C6 | Alarm | `warnung` | dringend: schnelle Glocke | 1,5 s | die Sturmglocke – jeder weiß sofort, was los ist | Geräusch | nein | 1 |
| C7 | Sieg | `sieg` | erleichtert: kurzer Hornruf aufwärts | 1,5 s | – | Geräusch | nein | 1 |
| C8 | Rückzug | `rueckzug` | gedrückt: Hornruf abwärts | 1,5 s | – | Geräusch | nein | 1 |

14 Aufnahmen. C1 und C2 werden schon heute gebraucht, C3–C8 erst mit dem Kampf.

### Paket D – Tiere, Wetter und Umgebung

| Nr | Ton | Auslöser (Ereignis) | Stimmung | Länge | Ikonisch wie … | Art | Je Volk | Stück |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | Huhn, Schwein, Esel, Schaf | `tier` (Hoftiere, selten und ortsabhängig) | gemütlich, ein wenig komisch | 0,6–1,0 s | das Schaf, das beim Scheren blökt | Stimme (Tier) | nein | 4 |
| D2 | Wild flieht | `tier` (Wild) | leise: Hufe, Flügelschlag | 0,8 s | – | Geräusch | nein | 1 |
| D3 | Donner nah und fern | `donner` | groß, aber weich | 2–4 s | – | Geräusch | nein | 2 |
| D4 | Wald bei Tag, Wald bei Nacht | Uhrzeit (Schleife) | Vögel und Blätter; Grillen und Käuzchen | 30–60 s | ersetzt Meer und Möwen, die es im Dorf nicht gibt | Schleife | nein | 2 |
| D5 | Wind in drei Stärken | Wetter (Schleife) | – | 20–30 s | – | Schleife | nein | 3 |
| D6 | Regen leicht, stark, auf dem Dach | Wetter (Schleife) | behaglich | 20–30 s | Regen auf dem Strohdach | Schleife | nein | 3 |
| D7 | Mühle, Schmiedefeuer, Fackel | nahe am Gebäude (Schleife) | leise, ortsabhängig | 10–20 s | – | Schleife | nein | 3 |
| D8 | Marschtritt eines Trupps | Wächter ziehen zum Banner (Schleife) | geordnet | 5–10 s | – | Schleife | nein | 1 |

7 Aufnahmen und 12 Schleifen.

### Umfang und Kosten (Schätzung)

| Paket | Aufnahmen | Dringlichkeit |
| --- | --- | --- |
| A Stimmen | 51 (Probe mit einem Volk: 9) | hoch – das ist Mattis' Wunsch „ikonische Sounds von Bewohnern und Einheiten“ |
| B Abbau und Bau | 32 | hoch – macht das Dorf lebendig |
| C Wehr | 14 (heute nötig: 5) | mittel |
| D Welt | 7 + 12 Schleifen | mittel |

Zusammen 104 kurze Töne und 12 Schleifen. Bisherige Töne mit Higgsfield (Mirelo SFX) kosteten laut
`assets/credits_log.csv` etwa 0,4 bis 0,75 Credits je Versuch (rund 0,25 Credits je Sekunde). Grob geschätzt: alle
kurzen Töne 50 bis 80 Credits, die Schleifen 30 bis 60, mit Neuversuchen entsprechend mehr. Die genauen Kosten stehen
je Paket im Storyboard (Kostenabfrage vor jeder Erzeugung).

### Woher die Töne kommen können

1. **Higgsfield erzeugen** (Mirelo SFX): passt für Geräusche. Für **Stimmen** ist offen, welches Modell kurze Rufe
   gut trifft – deshalb die Probe mit einem Volk zuerst.
2. **Higgsfield-Tonbibliothek** (Epidemic Sound, über die Higgsfield-Verbindung durchsuchbar; die Suche kostet
   nichts): Sie hat passende Geräusche – gefunden wurden unter anderem einzelne Axthiebe, Spitzhacke auf Stein,
   Hammer auf Holz, Amboss, Schaf und Horn. Für die Stimmen gab es nur „Höhlenmensch-Grunzer“, nichts Passendes.
   **Vorbehalt:** Anhören und Herunterladen verbrauchen ein eigenes Kontingent, und die Nutzung ist laut Higgsfield
   je Video geregelt („ein Download gilt für eine Spur in einem Video“). Ob die Töne in einem verkauften Spiel
   mitgeliefert werden dürfen, ist damit **nicht geklärt** – vor einer Nutzung im Spiel muss das geprüft werden. Für
   einen Trailer wäre sie geeignet. Es wurde nichts angehört und nichts heruntergeladen.
3. **Freie CC0-Bibliotheken** (wie die bisherigen Töne der Oberfläche): kostenlos und für den Verkauf unbedenklich,
   gut für Axt, Hammer, Schritte, Tiere, Wetter; für die Stimmen je Volk meist nichts Einheitliches.

Empfehlung: Geräusche aus CC0, wo es gute gibt, sonst erzeugen; Stimmen erzeugen.

### Entscheidungen für Mattis

1. **Sprache der Stimmen:** Fantasiesilben und Laute („Hm?“, „Hejo!“) oder echte deutsche Worte? Empfehlung:
   Fantasiesilben – sie brauchen keine Übersetzung und klingen in jeder Sprache gleich.
2. **Start:** Probe mit einem Volk (9 Stimmen) und Paket B zuerst? Empfehlung: ja, in dieser Reihenfolge.
3. **Quelle der Geräusche:** CC0 zuerst und nur den Rest erzeugen (Empfehlung) – oder alles einheitlich erzeugen?
4. **Je Volk:** nur die Stimmen und das Horn je Volk verschieden (Empfehlung, 52 der 104 Töne) – oder auch
   Werkzeuge und Gebäude?
