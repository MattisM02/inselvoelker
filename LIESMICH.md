# Inselvölker – Kurzanleitung

## Starten

1. Den Ordner `build\windows` öffnen.
2. Doppelklick auf **`Inselvoelker.exe`**.
3. Im Hauptmenü mit Hoch/Runter wählen und bestätigen (untere Taste der Tastenraute, Tastatur: Enter). Einträge: **Fortsetzen** (nur mit Spielständen; lädt die jüngste Partie direkt, ein einzelner Mensch sitzt sofort wieder am Brett), **Neues Spiel**, **Spiel laden** (nur mit Spielständen), **Anleitung**, darunter nebeneinander **Optionen** und **Spiel beenden** (mit Links/Rechts wechseln; Beenden fragt nach).
   - **Neues Spiel** öffnet zuerst die Tafel „Neues Spiel“: **Modus** (Klassisch / Archipel), Anzahl **Controller** (Geräte; die Tastatur zählt als einer), Anzahl **Spieler** (Menschen, mindestens so viele wie Controller) und **Brettgröße** (Normal / Groß / Sehr groß; darunter Felder, Häfen und Siegziel) und **Siegpunkte** (ab 5 bis zum Höchstwert des Bretts; unverändert gilt die Vorgabe der Brettgröße). Mehr Spieler als Controller: Mehrere teilen sich einen Controller und wählen dort nacheinander. **Weiter** führt in die Lobby; das Gerät, das „Weiter“ gedrückt hat, ist dort schon beigetreten.
   - **Lobby**: Jeder weitere Spieler drückt auf seinem Controller **irgendeine Taste** (Tastatur: jede Taste außer Esc) und hat sofort einen Platz mit einem freien Volk. Mit ⯇ ⯈ ein anderes Volk wählen, Bestätigen = bereit. Zurück löst „bereit“, nochmal Zurück verlässt den Platz. Sind alle bereit (mindestens 3), startet die Partie nach 1,5 Sekunden von selbst; **+**/Start startet sofort. Brettgröße und Siegziel stehen nur noch zur Ansicht da (gewählt in „Neues Spiel“). Spieler 1 wählt, sobald bereit, mit **⯅ ⯆** die **Spielgeschwindigkeit** (auch in den Optionen und im Pausemenü; Langsam / Normal / Schnell / Sehr schnell: dehnt oder kürzt Pausen und Einblendungen der Computerzüge, Werte in `data/balance.json` unter `bot_pace`). Die Geschwindigkeit gilt beim nächsten Mal als Vorbelegung. **Völker-Infos**: **Y** (Tastatur **I**, **F1** oder **Y**; Maus: das i neben dem Volksnamen) legt über die eigene Karte eine Tafel mit Porträt, Spielweise, Passiv, Aktiv mit Abklingzeit und Schwäche; ⯇ ⯈ blättert durch alle Völker, A wählt das gezeigte (wenn frei), Zurück schließt. Andere Spieler werden dabei nicht aufgehalten.
   - **Computergegner** in der Lobby: **X** füllt den nächsten freien Platz mit einem Computer (zufälliges freies Volk, Stufe Mittel; nie ein Volk, das ein Mensch gewählt hat). Gleich danach stellt man ihn ein: **⯇ ⯈** Volk, **⯅ ⯆** Stufe (Leicht, Mittel, Schwer), **A** fertig, **B** entfernt ihn. **RB** stellt den nächsten Computer noch einmal ein, **LB** entfernt den letzten. **Start** mit zu wenigen Plätzen füllt mit Computern (Mittel) auf, ein Mensch allein kann also sofort spielen.
   - **Wie zuletzt**: „Neues Spiel“ und die Lobby merken sich die letzte Runde (auch nach dem Beenden): Modus, Controller, Spieler, Brett, Siegpunkte, das Volk jedes Menschen und die Computer mit ihrer Stufe. Start füllt wieder auf so viele Plätze auf wie zuletzt, wenn gleich viele Menschen mitspielen. Beim Abwurf nach einer 7 ist ein Vorschlag schon eingestellt (vom größten Stapel), die Straßenwahl beginnt am Ende der zuletzt gebauten Straße, und „Online beitreten“ zeigt einen kopierten Code oder den vom letzten Mal schon an.
   - **Partiestart**: Die Kamera fliegt in knapp 2 Sekunden zur Insel, Felder, Zahlen und Figuren fallen an ihren Platz. **A** (auch Zurück oder Start) überspringt das; „Bewegung reduzieren“ lässt es weg.
   - Stufen im Vergleich: `godot --headless --path . --script res://tests/level_sim.gd -- 600` (Siegquote je Stufe). Ein Mensch plus Computer reicht für eine Partie. **F9** startet aus der Lobby sofort eine Testpartie.
   - **Testpartie** (Hauptmenü; nur mit dem Startargument `-- --dev`): allein mit einem Controller spielen. Modus „Gegen Computer“ (du spielst Platz 1, 2 oder 3 Computer den Rest) oder „Ein Controller für alle“ (du bedienst reihum jeden Platz). Modus „Zu zweit an einem Controller“ ebenfalls hier. Volk, Spielgeschwindigkeit (Langsam/Normal/Schnell/Sehr schnell) und Brettgröße wählbar. In der Partie öffnet **X** (Tastatur **F8**) die Testhilfen: +3 von jedem Rohstoff, nächsten Wurf festlegen, Sieg auslösen. Nur in der Testpartie.
   - **Spielstände**: 4 Plätze (`%APPDATA%\Inselvoelker\saves\slot_1..4.json`, im Code `user://saves`; Dateien aus dem früheren Ordner `%APPDATA%\Godot\app_userdata\Inselvölker` übernimmt das Spiel beim Start). Jede neue Partie belegt den nächsten freien Platz (sind alle belegt, wählt man, welcher überschrieben wird) und speichert am Ende jedes Zugs sowie beim Verlassen über das Pausemenü; dort gibt es auch **Speichern**. Im Hauptmenü zeigt **Spiel laden** alle 4 Plätze (Auswahl steht auf dem jüngsten Spielstand) (Wappen, offene Siegpunkte, Zug, Datum, Brett-Miniatur; **X** löscht mit Rückfrage). Beim Laden ordnet die Tafel „Wer spielt welches Volk?“ die Geräte neu zu (A, ⯇ ⯈, A; ⯅ = weiteres Volk am selben Controller). Fertige Partien geben ihren Platz frei. Test: `godot --headless --path . res://tests/save_test.tscn`.
   - **Spielernamen**: Jeder Mensch hat einen Namen (Vorschlag „Spieler 1..4“). Eingabe über eine Bildschirmtastatur (Steuerkreuz + A, B löscht, Start übernimmt; Maus und echte Tastatur gehen auch) mit den zuletzt benutzten Namen als Schnellauswahl (`user://spielernamen.json`): in der Lobby mit **⯅** (solange der Platz noch nicht bereit ist), in der Testpartie-Tafel über die Namenszeilen, beim Laden mit **Y**. In der Lobby und beim Laden liegt die Eingabe auf der Karte des Spielers und gehört nur seinem Gerät: Mehrere tippen gleichzeitig, alle anderen wählen weiter; gestartet wird erst, wenn niemand mehr tippt. Computer heißen „Computer – <Volk>“. Vor dem Startwurf stellt die Tafel „Wer spielt mit?“ alle vor (Name, Volk, Wappen, Farbe, Gerät; „teilen sich Controller 1“), jeder Mensch bestätigt mit A. Namen stehen in Spielerleiste, Abdeckbild, Würfel-, Handels- und Siegtexten und auf den Spielstand-Karten.
   - **Zurück (Rückgängig)**: Im eigenen Zug nimmt **B** (Maus: Rechtsklick, oder der Knopf „Zurück“ in der Aktionsleiste) die letzte Straße, Siedlung, Stadt oder den letzten Bank-/Hafentausch zurück, auch mehrere Schritte. Das geht nur, solange danach nichts aufgedeckt wurde: Würfeln, Karte kaufen oder ausspielen, Diebstahl, Spielerhandel, Volksfähigkeit oder ein Titelwechsel (Längster Handelsweg) beenden die Rücknahme. Nach dem Laden eines Spielstands beginnt sie neu.
   - **Protokoll und Verlauf**: oben rechts fünf Zeilen mit Wappen, jede bleibt mindestens 3 Sekunden stehen. Der **Verlauf** (die letzten 30 Ereignisse, nach Zügen gruppiert) öffnet sich im Pausemenü, per Klick aufs Protokoll oder mit **V**. Ausgespielte Entwicklungskarten und genutzte Volksfähigkeiten erscheinen groß in der Bildmitte; die Abklingzeit steht als „3 Züge“ / „bereit“ an der Spielerkarte. Am Spielende bleibt das Brett kurz stehen (Gebäude des Siegers leuchten), dann folgt die Siegtafel mit Punkten je Quelle, Punkteverlauf über die Runden, gewürfelten Zahlen und „Meiste Rohstoffe“. Gewinnt ein Computer gegen Menschen, heißt sie „Niederlage“ und nennt die fehlenden Punkte. Darunter wählt man mit ⯇ ⯈ und A: **Revanche** (gleiche Plätze, Völker, Computer und Optionen, neue Insel, ohne Vorstellungstafel), **Lobby** (nicht nach Testpartien) oder **Hauptmenü**.
   - **Volkskarte**: **K** (Controller: rechter Stickdruck, einzelner Joy-Con: Stickdruck) oder die Maus über der eigenen Spielertafel zeigt die Vor- und Nachteile des eigenen Volks als Bildkarte: grünes Plus, rotes Minus, der übliche Wert klein durchgestrichen daneben, unten die Fähigkeit mit Abklingzeit (Archipel: das eigene Monument). Alle Werte kommen aus `data/balance.json` bzw. `data/archipel.json` (`scripts/ui/volk_card.gd`). Dieselbe Karte zeigt die Völker-Tafel der Lobby (Y/I/K).
   - Das Spiel erkennt die Controllerart (Joy-Con links/rechts/Paar, Pro Controller, Xbox, PlayStation, Tastatur) und zeigt sie auf dem Platz an. Tastenbilder zeigen die **Lage** der Taste: unten = Bestätigen, rechts = Zurück.
   - **Anleitung** beginnt immer von vorne und spielt eine geführte erste Runde mit der echten Aktionsleiste: Der passende Knopf leuchtet, ein kurzer Hinweis steht daneben. Danach (oder gleich im ersten Bild) führt **Lektion 2: Erste Partie** durch eine kurze Partie gegen einen Computer: Aufbauphase selbst setzen, Entwicklungskarte kaufen, mit dem Computer handeln, Computerzug zusehen, Abwurf bei 7, Titel und Siegbedingung – ebenfalls mit Aktionsleiste, echtem Handelsfenster und kurzen Hinweisen an der Stelle.
   - **Optionen**: Lautstärke, „Rohstoffe offen“, „Karten nur beim Halten zeigen“, „Ertragstafel“ (immer: ausführlich, die eigene Tafel wartet auf A; nur bei Sturm: kurze Anzeige, Tafel nur wenn der Sturm einen Menschen betrifft, schließt von selbst; nie), Tastenbelegung, Anzeige/Sprache/Barrierefreiheit, **Erfolge & Statistik**, **Mitwirkende**, Zurück. Wird beim Verlassen gespeichert. Im Pausemenü dieselben Optionen (ohne Erfolge & Statistik und Mitwirkende).
   - **Erfolge & Statistik**: zwei Seiten, ⯇ ⯈ wechselt. Erfolge mit Symbol und Beschreibung (gesperrte grau); je Volk Partien, Siege, Siegquote und schnellster Sieg (`user://statistik.cfg`). Gezählt werden fertige Partien von Menschen, nicht nach Testhilfen. Ein neuer Erfolg erscheint kurz oben in der Mitte und auf der Siegtafel.
4. Im Spiel öffnet **+** (Tastatur: **Esc** oder **Tab**) das Pausemenü: Weiter, Regeln kurz, Verlauf, Optionen, Speichern, Zurück zum Hauptmenü. **Esc** ist überall Zurück (Auswahl abbrechen, Fenster schließen, Zug zurücknehmen), ebenso ein Rechtsklick; gibt es im Spiel nichts abzubrechen, öffnet Esc die Pause und schließt sie wieder.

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
   - SL/SR: Schultertasten (SL zoomt weg, SR heran; SL halten zeigt wieder die ganze Insel)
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
| Esc (Apple zusätzlich ⌘. oder ⌘⌫, iPad-Tastaturen haben kein Esc) | B (Zurück) |
| X | X |
| Y oder Z | Y |
| Q / E | SL / SR (Zoom weg / heran; Q halten oder Pos1: ganze Insel) |
| Tab (oder Esc im Spiel, wenn es nichts abzubrechen gibt) | + (Pause öffnen und schließen) |
| H | LT: Schnelltaste „Handeln“ |
| N | RT: Schnelltaste zu „Zug beenden“ |
| V | Verlauf der Ereignisse auf/zu |
| K | Rechter Stickdruck: Volkskarte |
| F | Linker Stickdruck: Archipel, Feld-Cursor (A öffnet die Feldkarte, X baut aus, B zurück) |
| I | Y in der Lobby (Völker-Infos); im Archipel: Erklärung zum gewählten Gebäude (Controller: Menü/Options) |
| F1 | Y in der Lobby (Völker-Infos); im Archipel: Anleitung |

In der Lobby tritt die Tastatur mit jeder Taste außer Esc bei. Die Tastatur ist ein Gerät; mehrere Spieler können sie sich über „Neues Spiel“ teilen.

**Maus:** gehört zur Tastatur. Linksklick in der Lobby tritt bei. Zeiger über einem Menüeintrag, einer Aktion oder einem Bauplatz markiert ihn, Linksklick bestätigt, Rechtsklick ist Zurück, das Mausrad zoomt. Auf Abdeckbild und schwebenden Würfeln genügt ein Klick irgendwo. Bei Mengen (Handel, Abwerfen, Fund) erhöht ein Linksklick auf den Rohstoff um 1, ein Rechtsklick verringert um 1; ein Klick daneben bestätigt. Kamera: Ziehen mit gedrückter linker Taste auf freier Fläche oder mit der mittleren Taste verschiebt das Brett (herangezoomt), das Mausrad zoomt zum Mauszeiger hin, Ziehen mit der rechten Taste dreht leicht um die Insel (bis 30°). Doppelklick mit der mittleren Taste oder Pos1 zeigt wieder die ganze Insel. Nur wer mit der Tastatur spielt, kann mit der Maus handeln.

## Neu bauen (für die KI-Agenten)

Nach einem Merge im Repo-Ordner ausführen:

```powershell
powershell -ExecutionPolicy Bypass -File tools\export_windows.ps1
```

Das Skript führt die Logiktests aus und legt dann `build\windows\Inselvoelker.exe` neu an.
Fehlen die Godot-Exportvorlagen, startet `-InstallTemplates` den Download vom offiziellen Godot-Release
mit Prüfung der SHA-512-Prüfsumme.

## Automatische Tests auf GitHub (für die KI-Agenten)

- **`tests`** (`.github/workflows/tests.yml`): bei jedem PR und jedem Push auf main, Ubuntu, Godot 4.8 headless,
  vier Reihen parallel (Logik, Testpartie, Speichern, ui_fuzz), etwa 5 Minuten. Die Prüfung „tests“ muss grün sein,
  bevor ein PR in main darf. Mergen mit `gh pr merge --squash --auto --delete-branch`: GitHub mergt von selbst,
  sobald die Prüfung grün ist.
- **`nacht`** (`.github/workflows/nacht.yml`): jede Nacht um 03:00 (Winterzeit) und von Hand mit `gh workflow run nacht`:
  alle langen Reihen, Online, Dauertest, Layout-Test unter xvfb, Golden-Vergleich nur als Bericht.
  Die Protokolle liegen als Artefakt `testberichte-<gruppe>` am Lauf (nur Texte und Bilder, nie eine exe).
- Neue Reihe für die Nacht: eine Zeile `name|godot-argumente` in `nacht.yml` ergänzen. Fehlt die Testdatei noch,
  wird die Zeile übersprungen.
- Golden-Bilder stammen von Windows; unter Linux weichen Schrift und Kantenglättung ab. Pflicht ist der Vergleich
  deshalb nur lokal.
