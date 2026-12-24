# Helden-Bibliothek für den Aufbau

Je Volk ein Anführer: ein markantes Low-Poly-Mesh auf dem Gerüst der Figuren-Bibliothek und **eine** Stärke als reine
Datenwerte. Keine Spiellogik: der Kern liest die Werte und verdrahtet sie selbst. Eigenständig, keine fremden Namen
oder Figuren. Ändert keine bestehende Spiel-Datei.

| Datei | Inhalt |
| --- | --- |
| `held.gd` | Schnittstelle: `mesh`, `material`, `staerke`, `name_vorschlag`, `form`, `transform`, Konstanten |
| `held_netz.gd` | die vier Meshes |
| `demo_helden.gd`, `scenes/aufbau/demo_helden.tscn` | Vorschau (alle vier mit allen Tätigkeiten) und Kontaktbögen |
| `helden_test.gd` | Test (CI-Reihe `aufbau`) |

## Benutzen

```gdscript
const Held = preload("res://scripts/aufbau/inhalt/helden/held.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")

var mm := MultiMesh.new()
mm.transform_format = MultiMesh.TRANSFORM_3D
mm.use_custom_data = true
mm.mesh = Held.mesh("bergvolk", volksfarbe)         # ein Mesh je Volk, zwischengemerkt
mm.instance_count = 1
var mi := MultiMeshInstance3D.new()
mi.multimesh = mm
mi.material_override = Held.material()               # derselbe Shader wie bei allen Menschen
# je Bild:
mm.set_instance_transform(0, Held.transform(ort, gier))        # Ursprung am Boden, um GROESSE vergrößert
mm.set_instance_custom_data(0, Color(takt, P.MARSCH, 0.0, 0.0))  # Kanäle wie in der Figuren-Bibliothek
```

Kanäle, Tempo (`P.TEMPO`), Schrittlängen (`P.SCHRITT`), Ereignisse und Überblenden sind genau die der
Figuren-Bibliothek (`scripts/aufbau/inhalt/figuren/LIESMICH.md`). Für den Held gilt: **Schrittlänge mal
`Held.GROESSE`**, sonst rutschen die Füße (`takt += strecke / (P.SCHRITT[nr] * Held.GROESSE) * TAU`).

## Schnittstelle

| Aufruf | Ergebnis |
| --- | --- |
| `Held.VOELKER` | `["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"]` |
| `Held.mesh(volk, farbe)` | `ArrayMesh`, Schnittfarbe `farbe` (Gürtel, Zierde, Wappenfeld) |
| `Held.material()` | `ShaderMaterial` der Figuren, ein Material für alle Helden |
| `Held.staerke(volk)` | `{art, wert, radius, ziel, text}`, beim Waldläufer zusätzlich `sicht` (Kopie) |
| `Held.name_vorschlag(volk)` | neutraler Titel, z. B. „Schildwart“ |
| `Held.form(volk)` | `circle`, `triangle`, `diamond`, `square` wie bei den Figuren |
| `Held.transform(ort, gier)` | Instanz-Transform mit Größenfaktor |
| `Held.GROESSE` | 1,12: Der Held ist 12 % größer als die Maße im Mesh (mit Helm ~2,0 m) |
| `Held.TAETIGKEITEN` | Name → Nummer der Tätigkeiten, die der Held beherrscht |

Maße im Mesh: 1 Einheit = 1 m, Ursprung am Boden in der Mitte, Blick +Z, Waffe in der rechten Hand (nach +Z in der
Ruhepose), Schild am linken Unterarm, Umhang hinter dem Rücken. Zwischen 1700 und 2300 Flächen je Held (ein Wächter hat rund 1300, der Test verlangt mindestens das 1,1-Fache).

## Die vier Helden

Gemeinsam: derselbe Körper wie bei den Insulanern und Wächtern (Figuren 2: `_beine2`, `_rumpf`, `_arme2`, `_kopf2` mit
Gesicht, Händen und Stiefeln), dazu eigene Tracht, ein Umhang mit dem **großen Volkszeichen auf dem Rücken**, Zeichen
auf Schild und Brust, Schulterschmuck, goldene Beschläge und eine Stabwaffe. Haare und Bart sind fest (Gruppe 0), sie
hängen nicht vom Keim ab: ein Held sieht immer gleich aus. Das Dreieck des Bergvolks ist ein echtes Dreieck (eigenes
Prisma): der Zylinder mit drei Segmenten wird von Godot zu vier Ecken aufgeweitet und ergäbe eine Raute. Das
Schildzeichen ist für die bewaffneten Haltungen aufrecht (Schildarm ~85° vorgebeugt, `SCHILD_KIPP`); mit hängendem
Arm (warten, gehen) zeigt seine Spitze nach vorn.
Alle Tätigkeiten der Wächter (wache, marsch, waffe_tragen, ueben, angriff, block) und die zivilen (warten, gehen,
laufen, jubeln, winken, umsehen) laufen ohne Änderung.

| Volk | Titel | Aussehen | Stärke (`art`) | `wert` | `radius` | `ziel` |
| --- | --- | --- | --- | --- | --- | --- |
| Bergvolk | Schildwart | Stahlhelm mit Kamm, Bart, Schulterplatten, Pelzkragen, großer Nietenschild, Streithammer | `panzerung` | 0,25 | 6 m | der Held und Wächter im Umkreis erhalten 25 % weniger Schaden |
| Handelsliga | Marktmeister | breiter Hut mit Feder, langer Mantel, Kette, Beutel, Stab mit Münzring und Waage, Zierschild | `baukosten` | 0,15 | 12 m | Bauten im Umkreis kosten 15 % weniger Rohstoffe |
| Waldläufer | Pfadmeister | Kapuzenumhang mit Blattsaum, Geweih, Köcher, Blattschild, Speer mit Wimpel | `tempo_sicht` | 0,2 (Tempo), `sicht` 0,3 | 0 | nur der Held: 20 % schneller, 30 % weitere Sicht |
| Seefahrerbund | Fahrtenführer | Dreispitz, Seemannsrock mit Messingknöpfen, Epauletten, Seil, Eckschild mit Wellenband, Anker-Standarte | `ansturm` | 0,2 | 5 m | der Held und Wächter im Umkreis schlagen 20 % härter zu |

`wert` ist immer ein Anteil (0,25 = 25 %), `radius` in Metern um den Helden (0 = nur der Held selbst). Die Werte
sind bewusst klein, damit ein Held eine Hilfe bleibt. Wie sie sich mit dem Rest der Regeln verrechnen (zum Beispiel
ob zwei Helden derselben Art sich addieren), entscheidet der Kern.

`text` ist ein fertiger Spielertext auf Deutsch für Tooltips. Übersetzungen kommen über den Kern.

## Vorschau

```
godot --audio-driver Dummy --screen 1 --path . res://scenes/aufbau/demo_helden.tscn
godot --audio-driver Dummy --screen 1 --path . res://scenes/aufbau/demo_helden.tscn -- --bilder=<ordner>
```

Das zweite legt Bildnisse (vorn, hinten, Seite), einen Größenvergleich und je Tätigkeit einen Kontaktbogen mit
sechs Phasen ab. Die Beschriftung steht immer als Streifen unter dem Bild. Fertige Bilder:
`entwuerfe/aufbau_neu/helden/`.

## Test

```
godot --headless --audio-driver Dummy --path . -s res://scripts/aufbau/inhalt/helden/helden_test.gd
```

Prüft Meshes (Gelenke, Maße, Umhang, Fläche), die vier Stärken (Felder, Art, Wertebereich, Kopie), Titel, Formen,
Tätigkeiten und die Vorschau-Szene.
