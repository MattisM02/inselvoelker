# Inselvölker – Kurzanleitung

## Starten

1. Den Ordner `build\windows` öffnen.
2. Doppelklick auf **`Inselvoelker.exe`**.
3. Im Hauptmenü mit Hoch/Runter wählen und bestätigen (untere Taste der Tastenraute, Tastatur: Enter).
   - **Spielen** führt in die Lobby: Jeder Spieler drückt auf seinem Controller **irgendeine Taste** und hat sofort einen Platz mit einem freien Volk. Mit ⯇ ⯈ ein anderes Volk wählen, Bestätigen = bereit. Zurück löst „bereit“, nochmal Zurück verlässt den Platz. Sind alle bereit (mindestens 3), startet die Partie nach 1,5 Sekunden von selbst; **+**/Start startet sofort.
   - **Computergegner** in der Lobby: **X** füllt den nächsten freien Platz mit einem Computer (zufälliges freies Volk, Stufe Mittel). Gleich danach stellt man ihn ein: **⯇ ⯈** Volk, **⯅ ⯆** Stufe (Leicht, Mittel, Schwer), **A** fertig, **B** entfernt ihn. **RB** stellt den nächsten Computer noch einmal ein, **LB** entfernt den letzten. **Start** mit zu wenigen Plätzen füllt mit Computern (Mittel) auf, ein Mensch allein kann also sofort spielen.
   - **Schnelles Spiel** im Hauptmenü: sofort eine Partie gegen 3 Computer (Mittel) auf dem Standardbrett.
   - Stufen im Vergleich: `godot --headless --path . --script res://tests/level_sim.gd -- 600` (Siegquote je Stufe). Ein Mensch plus Computer reicht für eine Partie. **F9** startet aus der Lobby sofort eine Testpartie.
   - **Testpartie** (Hauptmenü; nur beim Start aus dem Quellordner oder mit `-- --dev`, im exportierten Spiel ausgeblendet): allein mit einem Controller spielen. Modus „Gegen Computer“ (du spielst Platz 1, 2 oder 3 Computer den Rest) oder „Ein Controller für alle“ (du bedienst reihum jeden Platz). Volk, Tempo der Computer (Langsam/Normal/Schnell) und Brettgröße wählbar. In der Partie öffnet **X** (Tastatur **F8**) die Testhilfen: +3 von jedem Rohstoff, nächsten Wurf festlegen, Sieg auslösen. Nur in der Testpartie.
   - **Spielstände**: 4 Plätze (`user://saves/slot_1..4.json`). Jede neue Partie belegt den nächsten freien Platz (sind alle belegt, wählt man, welcher überschrieben wird) und speichert am Ende jedes Zugs sowie beim Verlassen über das Pausemenü; dort gibt es auch **Speichern**. Im Hauptmenü setzt **Fortsetzen** die zuletzt gespeicherte Partie fort, **Spiel laden** zeigt alle 4 Plätze (Wappen, offene Siegpunkte, Zug, Datum, Brett-Miniatur; **X** löscht mit Rückfrage). Beim Laden ordnet die Tafel „Wer spielt welches Volk?“ die Geräte neu zu (A, ⯇ ⯈, A; ⯅ = weiteres Volk am selben Controller). Fertige Partien geben ihren Platz frei. Test: `godot --headless --path . res://tests/save_test.tscn`.
   - **Spielernamen**: Jeder Mensch hat einen Namen (Vorschlag „Spieler 1..4“). Eingabe über eine Bildschirmtastatur (Steuerkreuz + A, B löscht, Start übernimmt; Maus und echte Tastatur gehen auch) mit den zuletzt benutzten Namen als Schnellauswahl (`user://spielernamen.json`): in der Lobby mit **⯅** (solange der Platz noch nicht bereit ist), in der Testpartie- und Zu-zweit-Tafel über die Namenszeilen, beim Laden mit **Y**. Computer heißen „Computer – <Volk>“. Vor dem Startwurf stellt die Tafel „Wer spielt mit?“ alle vor (Name, Volk, Wappen, Farbe, Gerät; „teilen sich Controller 1“), jeder Mensch bestätigt mit A. Namen stehen in Spielerleiste, Abdeckbild, Würfel-, Handels- und Siegtexten und auf den Spielstand-Karten.
   - **Zurück (Rückgängig)**: Im eigenen Zug nimmt **B** (Maus: Rechtsklick, oder der Knopf „Zurück“ in der Aktionsleiste) die letzte Straße, Siedlung, Stadt oder den letzten Bank-/Hafentausch zurück, auch mehrere Schritte. Das geht nur, solange danach nichts aufgedeckt wurde: Würfeln, Karte kaufen oder ausspielen, Diebstahl, Spielerhandel, Volksfähigkeit oder ein Titelwechsel (Längster Handelsweg) beenden die Rücknahme. Nach dem Laden eines Spielstands beginnt sie neu.
   - **Protokoll und Verlauf**: oben rechts fünf Zeilen mit Wappen, jede bleibt mindestens 3 Sekunden stehen. Der **Verlauf** (die letzten 30 Ereignisse, nach Zügen gruppiert) öffnet sich im Pausemenü, per Klick aufs Protokoll oder mit **V**. Ausgespielte Entwicklungskarten und genutzte Volksfähigkeiten erscheinen groß in der Bildmitte; die Abklingzeit steht als „3 Züge“ / „bereit“ an der Spielerkarte. Am Spielende bleibt das Brett kurz stehen (Gebäude des Siegers leuchten), dann folgt die Siegtafel mit Punkten je Quelle, gewürfelten Zahlen und „Meiste Rohstoffe“; zurück erst mit A.
   - Das Spiel erkennt die Controllerart (Joy-Con links/rechts/Paar, Pro Controller, Xbox, PlayStation, Tastatur) und zeigt sie auf dem Platz an. Tastenbilder zeigen die **Lage** der Taste: unten = Bestätigen, rechts = Zurück.
   - **Anleitung** spielt eine geführte erste Runde. Danach (oder gleich im ersten Bild) führt **Lektion 2: Erste Partie** durch eine kurze Partie gegen einen Computer: Aufbauphase selbst setzen, Entwicklungskarte kaufen, mit dem Computer handeln, Computerzug zusehen, Abwurf bei 7, Titel und Siegbedingung – mit Bildtafeln statt langer Texte.
   - **Optionen**: Lautstärke, „Karten nur beim Halten zeigen“, Brettgröße, **Tempo der Computer** (Langsam / Normal / Schnell: dehnt oder kürzt Pausen und Einblendungen der Computerzüge, Werte in `data/balance.json` unter `bot_pace`; gilt für Partien und geladene Spielstände), **Spiel beenden**. Wird beim Verlassen gespeichert.
4. Im Spiel öffnet **+** (Tastatur: **Tab** oder **Esc**) das Pausemenü: Weiter, Regeln kurz, Verlauf, Optionen, Speichern, Zurück zum Hauptmenü. Esc geht zuerst zurück, wo das etwas bewirkt (Auswahl abbrechen, Zug zurücknehmen), sonst öffnet es die Pause.

Die Exe ist eine einzelne Datei. Du kannst sie auf den Desktop kopieren oder eine Verknüpfung anlegen.
Windows fragt beim ersten Start eventuell nach („Der Computer wurde durch Windows geschützt“):
**Weitere Informationen → Trotzdem ausführen**. Das kommt, weil die Datei nicht signiert ist.

## Joy-Cons verbinden (Bluetooth)

1. Windows-Einstellungen → **Bluetooth und Geräte** → **Gerät hinzufügen** → **Bluetooth**.
2. Am Joy-Con die kleine runde **Sync-Taste** (an der Schiene, zwischen SL und SR) gedrückt halten,
   bis die grünen Lämpchen hin und her laufen.
3. In der Liste „Joy-Con (L)“ bzw. „Joy-Con (R)“ anklicken. Für jeden Joy-Con wiederholen.
4. Joy-Con **quer** halten (Schiene zeigt zu dir hoch, SL/SR oben). Ein Joy-Con reicht pro Spieler:
   - Stick: bewegen und wählen
   - A/B/X/Y: die vier Knöpfe unter dem Daumen
   - SL/SR: Schultertasten
   - + bzw. −: Start und Pause
5. Erst die Joy-Cons verbinden, dann das Spiel starten. Trennt sich ein Joy-Con mitten in der Partie,
   pausiert das Spiel. Ein beliebiger freier Controller übernimmt den Platz mit A.

Wenn ein Joy-Con nicht reagiert: in den Bluetooth-Einstellungen entfernen und neu koppeln.
Ein Spiel mit Joy-Cons ist bisher nicht getestet, nur mit Tastatur. Bitte melde, wenn eine Taste anders belegt ist als hier beschrieben.

**Schnelltasten in deinem Zug:** **LT** (PlayStation L2, Nintendo ZL, Tastatur H) öffnet sofort „Handeln“ (B führt zurück). **RT** (R2, ZR, Tastatur N) springt auf „Zug beenden“ – bestätigt wird mit A, damit kein Zug aus Versehen endet. Ein quer gehaltener Joy-Con hat keine Trigger.

## Tastatur (Notlösung, ein Spieler)

| Taste | wirkt wie |
| --- | --- |
| Pfeiltasten oder W A S D | Stick / Steuerkreuz |
| Enter oder Leertaste | A |
| Esc oder Rücktaste | B |
| X | X |
| Y oder Z | Y |
| Q / E | SL / SR |
| Tab (im Spiel auch Esc) | + (Start, Pause) |
| H | LT: Schnelltaste „Handeln“ |
| N | RT: Schnelltaste zu „Zug beenden“ |
| V | Verlauf der Ereignisse auf/zu |

Die Tastatur belegt nur **einen** Spielerplatz. Für eine Partie mit 3–4 Spielern braucht es also Controller.

**Maus:** gehört zur Tastatur. Linksklick in der Lobby tritt bei. Zeiger über einem Menüeintrag, einer Aktion oder einem Bauplatz markiert ihn, Linksklick bestätigt, Rechtsklick ist Zurück, das Mausrad zoomt. Auf Abdeckbild und schwebenden Würfeln genügt ein Klick irgendwo. Bei Mengen (Handel, Abwerfen, Fund) erhöht ein Linksklick auf den Rohstoff um 1, ein Rechtsklick verringert um 1; ein Klick daneben bestätigt. Kamera: Ziehen mit gedrückter linker Taste auf freier Fläche oder mit der mittleren Taste verschiebt das Brett (herangezoomt), das Mausrad zoomt zum Mauszeiger hin, Ziehen mit der rechten Taste dreht leicht um die Insel (bis 30°). Doppelklick mit der mittleren Taste oder Pos1 zeigt wieder die ganze Insel. Nur wer mit der Tastatur spielt, kann mit der Maus handeln.

## Neu bauen (für die KI-Agenten)

Nach einem Merge im Repo-Ordner ausführen:

```powershell
powershell -ExecutionPolicy Bypass -File tools\export_windows.ps1
```

Das Skript führt die Logiktests aus und legt dann `build\windows\Inselvoelker.exe` neu an.
Fehlen die Godot-Exportvorlagen, startet `-InstallTemplates` den Download vom offiziellen Godot-Release
mit Prüfung der SHA-512-Prüfsumme.
