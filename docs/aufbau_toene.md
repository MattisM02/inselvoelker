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

## Töne: was es gibt und was fehlt

Bisher nutzt das Dorf nur vorhandene Töne der Oberfläche (Wählen, Zurück, Setzen, Abgelehnt, Pause, Glocke bei
„fertig“). Neue Toneffekte kosten Higgsfield-Credits und brauchen Mattis' OK (Storyboard zuerst) – deshalb hier nur
die Wunschliste. Die Zeitpunkte liefert die Figuren-Bibliothek schon bildgenau (`FigPosen.EREIGNISSE`, `AUFPRALL`),
das Wetter meldet `donner` und `art_geaendert`, die Tiere `aufgescheucht`.

### Abbau

| Ton | Auslöser (liegt schon vor) | Hinweis |
| --- | --- | --- |
| Axthieb in Holz (3 Varianten) | `schlag` der Axt | trocken, kurz |
| Baum knarrt und fällt, Aufschlag | Baum kippt (Stufe VOLL → HALB) | ein Ton mit zwei Teilen |
| Hacke auf Stein (3 Varianten), Geröll | `schlag`, `nachschlag` der Hacke | hell, mit Splittern |
| Spaten sticht in Lehm, Lehmwurf | `stich`, `wurf` | dumpf, feucht |
| Sichel durch Halme, Bündel ablegen | `schnitt`, `ablegen` | leises Rauschen |
| Schere am Schaf, Schaf blökt | `schnitt`, `vlies` | Blöken selten |
| Schritte auf Gras, auf Pflaster | `tritt` beim Tragen | sehr leise, nur nah an der Kamera |
| Last ablegen im Lager | Insulaner liefert ab | Holz, Stein, Sack je ein Ton |

### Bau und Dorf

| Ton | Auslöser | Hinweis |
| --- | --- | --- |
| Hammer auf Holz (3 Varianten) | `schlag` des Hammers | zwei Stärken (der zweite Schlag ist leichter) |
| Gebäude fertig (Richtfest-Glocke, Holz setzt sich) | Ereignis `built` | ersetzt die geliehene Glocke |
| Weg legen (Stein auf Stein), Zaun setzen (Pfahl) | Befehl `deco` | je ein kurzer Ton |
| Abräumen | Befehl `clear` | kurzes Poltern |
| Neuer Insulaner (Tür, kurzer Ruf) | Insulaner entsteht | freundlich |
| Mühle, Schmiedefeuer, Amboss | Schleife nahe am Gebäude | leise, ortsabhängig |
| Hühner, Schwein, Esel, Schafe | Tiere am Hof | selten, ortsabhängig |
| Wild flieht (Hufe, Flügelschlag) | `aufgescheucht` | leise |
| Fackel entzündet sich, Feuerknistern | Dämmerung | Schleife nur nah |

### Umgebung und Wetter

| Ton | Auslöser | Hinweis |
| --- | --- | --- |
| Wald bei Tag (Vögel, Blätter), bei Nacht (Grillen, Käuzchen) | Uhrzeit | zwei Schleifen statt Meer und Möwen |
| Wind in drei Stärken | `wetter.wind()` | Schleife, überblendet |
| Regen leicht und stark, Regen auf Dach | `wert("regen")` | Schleife |
| Donner nah und fern | Signal `donner` | zwei Varianten |

### Wehr und Kampf (erst nach Mattis' Entscheidung zum Kampf)

| Ton | Auslöser | Hinweis |
| --- | --- | --- |
| Amboss: Waffe fertig | Schmiede liefert | hell |
| Speerstoß beim Üben, Schildschlag | Übung an der Kaserne | zwei Varianten |
| Marschtritt eines Trupps | Wächter ziehen zum Banner | Schleife nach Truppgröße |
| Banner gesetzt (Horn) | Befehl `rally` | kurzes Signal je Volk denkbar |
| Waffen klirren, Treffer, Fall | Kampf | offen |
| Alarmglocke, Sieg- und Rückzugssignal | Kampf | offen |

Geschätzt 35 bis 45 kurze Töne und 6 bis 8 Schleifen. Vorschlag: in zwei Paketen erzeugen (Abbau/Bau zuerst), je
Paket ein Storyboard mit Kosten zur Freigabe.
