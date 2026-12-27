# Tests

Ein Befehl startet alle Testreihen, parallel, mit Zeitlimit je Reihe, und endet mit einer Tabelle
Reihe | Prüfungen | Fehler | Dauer | CPU | RAM. Exitcode 0 nur, wenn jede Reihe sauber endet.

```sh
tools/alle_tests.sh                 # alle Reihen, 3 zugleich
tools/alle_tests.sh --schnell       # rasche Reihen, für jeden PR
tools/alle_tests.sh -j 6            # mehr Reihen zugleich
tools/alle_tests.sh --prozesse 2    # zusätzlich höchstens 2 Godot-Prozesse zugleich
tools/alle_tests.sh --nur=logik_1,save
tools/alle_tests.sh --wiederholen=10 --nur=sofa   # Wackler suchen
tools/alle_tests.sh --liste         # Reihen mit Zweck und Zeitlimit
```

Unter Windows ebenso `powershell -File tools/alle_tests.ps1 …`; beide rufen `tools/alle_tests.py` (Python 3.8+,
ohne Zusatzpakete). Godot kommt aus der Umgebungsvariable `GODOT`, sonst aus dem bekannten Windows-Pfad, sonst aus
dem PATH. Vorab läuft einmal `--import` (ein frischer Checkout hat keine importierten Bilder und Töne; ohne das
scheitern Reihen an fehlenden Ressourcen). Alles läuft `--headless --audio-driver Dummy`; es öffnet sich kein Fenster.

Als Fehler zählt: Exitcode ≠ 0 (auch ein Absturz wie Exit 139 oder 0xC0000005 nach lauter bestandenen Prüfungen),
fehlende Ergebniszeile, gemeldete Fehler, Zeitüberschreitung (dann endet der ganze Prozessbaum der Reihe, nie fremde
Godot-Prozesse). Reihen mit „streng“ werten zusätzlich jede Zeile mit `FEHLER` oder `SCRIPT ERROR` als Fehler, so wie
`run_tests.gd` es tut, wenn es sie selbst startet. Die Ausgabe jeder Reihe liegt im Log-Ordner (letzte Zeile).

`-j` zählt Kerne: Gemessen braucht jede Reihe höchstens etwa einen Kern, auch die Online-Reihen mit drei Prozessen
(sie warten fast nur auf die Leitung); Ausnahme invarianten (Fäden, ~6 Kerne, `KERNE` im Läufer). CPU und RAM in der Tabelle sind die Summe aller Prozesse einer Reihe
(Windows-Job-Objekt; anderswo „-“). `--prozesse` begrenzt die Godot-Prozesse; eine Reihe mit mehr Prozessen läuft
dann allein.

## Schnell und lang

`--schnell` (für jeden PR): logik_1/2, archipel_regeln_1/2, netz, archipel_netz, controller, sofa, layout,
archipel_eingabe, online_lobby, archipel_bildschirm, maus, beitritt, lochstanzen. Alle übrigen nur in der vollen
Runde: ganze Partien (dauertest, testpartie, save, ui_fuzz mit Varianten) und echte Mehrprozess-Online-Reihen.

Lange Reihen laufen in Teilen zugleich, ohne dass eine Prüfung wegfällt: `run_tests.gd`, `archipel_tests.gd` und
`dauertest.tscn` nehmen `-- --teil=K/N` (jeder N-te Test bzw. jede N-te Partie; schwere Tests verteilt
`run_tests.gd` nach gemessener Dauer). `run_tests.gd` startet allein zusätzlich maus, archipel_eingabe, sofa,
controller und layout als Unterprozesse; der Läufer startet sie als eigene Reihen und lässt sie dort mit
`-- --ohne=…` aus. `run_tests.gd` und `archipel_tests.gd` nennen am Ende ihre langsamsten Tests.

## Reihen

| Reihe | Datei | prüft |
|---|---|---|
| logik_1/2 | `tests/run_tests.gd` | Spiellogik, Regeln, Bots, Speichern, Ansichten |
| archipel_regeln_1/2 | `tests/archipel_tests.gd` | Regeln des Archipels |
| archipel_netz | `tests/archipel_net_test.gd` | Archipel-Regelkern über die Leitung, Host und Gast in einem Prozess |
| aufbau_regeln | `tests/aufbau_tests.gd` | Aufbau (dritter Modus): Regelkern und Computergegner |
| aufbau_bildschirm | `tests/aufbau_screen_test.tscn` | Aufbau: Bildschirm und Bedienung |
| aufbau_stufen | `tests/aufbau_stufen_test.gd` | Aufbau: Leicht, Mittel, Schwer gegeneinander, je Paarung 48 feste Partien mit wechselnder Sitzfolge; die stärkere Stufe muss deutlich öfter gewinnen und mehr Punkte sammeln |
| aufbau_speichern | `tests/aufbau_save_test.gd` | Aufbau: Spielstand – geladen derselbe Stand, spielt Schritt für Schritt gleich weiter; atomar (Zwischendatei, Sicherung, kaputte Datei beiseite); verformte Dateien bauen keine Partie |
| aufbau_netz | `tests/aufbau_net_test.gd` | Aufbau über die Leitung, Host und Gast in einem Prozess: Mitschrift nachspielen, kein Zufall beim Gast, falsche Wünsche, Abbruch, Neuabgleich |
| netz | `tests/net_test.gd` | Netzwerkschicht, Protokoll, Regelprüfung am Host |
| netz_fuzz | `tests/net_fuzz_test.gd` | kaputte, zu große, fremde Nachrichten an den Host |
| netz_browserweg | `tests/web_weg_test.gd` | Spielprotokoll über einen Relay-Dienst wie `web/dienst` (Browser-Weg): Mitschnitt, falscher Code, Wiederholung, veränderte Pakete, Müll, Flut, gefälschte Züge, Kartenleck |
| netz_lag | `tests/net_lag_test.gd` | Verzögerung, Verlust, Ausfall; jeder Fall in eigenem Prozess |
| treffen | `tests/meet_test.gd` | kurzer Code: nachgebaute Vermittlung, STUN, Rundruf |
| lochstanzen | `tests/punch_test.gd` | Lochstanzen durch nachgebaute Heimrouter |
| testpartie | `tests/testpartie_test.tscn` | Testpartie mit Bots, Testhilfen, Bots in der Lobby, ein Controller für alle |
| save | `tests/save_test.tscn` | Spielstände mit der echten Hauptszene |
| ui_fuzz (+ 7 Varianten) | `tests/ui_fuzz.tscn` | zufällige Tasten durch Menü, Tutorial, Lobby, Partie; Varianten wie im Nachtlauf |
| dauertest_1/2 | `tests/dauertest.tscn` | ganze Partien je Modus und Spielerzahl bis zum Sieg, Hänger, Anzeigen, Speicher |
| layout | `tests/layout_test.tscn` | Knöpfe bewegen sich nie (0 px bei Hover, Fokus, Textänderung) |
| maus | `tests/mouse_test.tscn` | Mausbedienung |
| archipel_bildschirm | `tests/archipel_screen_test.tscn` | Archipel-Bildschirm: Partie nur Computer, dann Mensch an der Tastatur |
| archipel_eingabe | `tests/archipel_input_test.tscn` | Archipel nur mit Controllern bzw. nur Tastatur, Menü bis Siegtafel |
| controller | `tests/controller_test.tscn` | Controller getrennt/verbunden, Fokusverlust, mitten in Handel und Angebot |
| sofa | `tests/sofa_test.tscn` | vier Menschen an einem Rechner, fremde Geräte bewirken nichts |
| beitritt | `tests/join_test.tscn` | Beitrittsablauf der Lobby |
| online_lobby | `tests/online_test.tscn` | Menü, Code-Eingabe, Lobby von Host und Gast |
| online_beitritt(_archipel) | `tests/online_join_test.tscn` | Gast tippt den Code wie ein Mensch (zwei Instanzen) |
| online_partie | `tests/online_game_test.tscn` | zwei Instanzen spielen online eine ganze Partie |
| archipel_online | `tests/archipel_online_test.tscn` | dasselbe im Archipel |
| aufbau_online | `tests/aufbau_online_test.tscn` | dasselbe im Aufbau: Modus in der Lobby, Startplätze, Menü ohne Pause, Abbruch und Rückkehr, zurück in die Lobby |
| dorf_text | `tests/dorf_text_test.tscn` | Aufbau: kein Text ragt über Rahmen, innere Linie oder Nachbarn (Leiste, Tafeln, alle Karten, Chat) |
| online_stress(_archipel) | `tests/online_stress_test.tscn` | Host und zwei Gäste unter schlechter Leitung bis zum Sieg |
| online_mehrprozess | `tests/online_multi_test.gd` | Online in 2–4 Prozessen, Zustandsvergleich nach jedem Schritt |
| invarianten_klassisch/_archipel | `tests/invarianten.gd` | Regel-Invarianten über 200 Zufallspartien (wie der Nachtlauf) |

Nicht im Läufer: `golden_test` (Bildvergleich, braucht ein Fenster, läuft im Nachtlauf) und alles, was misst statt
prüft: `ki_sim.gd`, `level_sim.gd`, `sim.gd`, `balance_report.gd`, `optimize_balance.gd`, `archipel_sim.gd`,
`trade_sim.gd` (Balance), `rl_env_server.gd` (Lernumgebung).

## Wackler, die behoben sind

- `run_tests.gd`: Sprache hing von System und Reihenfolge ab (`I18n.english` lädt die englische Tabelle, danach
  übersetzte `tr()` in allen folgenden Tests). Jetzt fest Deutsch zu Beginn.
- `meet_test.gd`: feste Ports 24851/24861 kollidierten mit `net_lag_test.gd` (ab 24860) und mit Tests anderer Zweige
  auf demselben Rechner. Jetzt sucht es freie Ports.
- `online_stress_test.gd`: Gast 0 war genau so lange weg (15 s) wie der Host höchstens wartet
  (`NetLink.HOST_TIMEOUT_MAX_MS`); kam er knapp vorher zurück, wurde er nie vertreten. Jetzt 5 s länger.
- `online_stress_test.gd`: Der kurze Ausfall von Gast 0 (2,5 s) war kürzer als die Schwelle für „hakt“
  (`NetProto.STALL_MS`, 3 s); die geprüfte Meldung kam nur manchmal. Jetzt 4,5 s (weiter keine Trennung).
- `controller_test.gd`: Die Schutzzeit nach einer Trennung wartete mit einem Timer; der bekommt im ersten Bild das
  ganze Bild-Delta gutgeschrieben und feuerte unter Last real zu früh, das Spiel (Uhr `Time.get_ticks_msec`)
  ignorierte den Tastendruck noch. Jetzt wartet der Test auf derselben Uhr.
