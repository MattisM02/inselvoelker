# Steam: Vorbereitung, Erfolge, Checkliste

Stand 17.12.2026. Das Spiel läuft ohne Steam vollständig; die Steam-Anbindung ist eine dünne Schicht
(`scripts/platform/steam.gd`), die nur etwas tut, wenn GodotSteam eingebaut ist.

## Steam-Schicht

- `scripts/platform/steam.gd`: `init()` beim Start (main.gd), `tick()` jedes Bild, `unlock(id)` für Erfolge.
  Ohne GodotSteam (Singleton `Steam` fehlt) gibt `init()` false zurück, und es passiert nichts außer einem
  lokalen Vermerk in `user://achievements.cfg`. Mit Steam werden lokal schon freigeschaltete Erfolge beim
  Start nachgereicht.
- `scripts/platform/achievements.gd`: Liste der Erfolge und der Beobachter einer Partie (`Tracker`), der die
  Spielereignisse auswertet. Erfolge zählen nur für menschliche Spieler an diesem Rechner (online zählt jeder
  Rechner nur seine eigenen Plätze); nach Testhilfen (Rohstoffe geben, Sofortsieg) und in der Testpartie (`--dev`)
  zählt die Partie nicht. Erfolge aus rücknehmbaren Aktionen (Bauen, Bankhandel) gelten erst, wenn die Aktion
  bleibt (Rückgängig verwirft sie). Das Archipel (`ArchipelTracker`) zählt für Erste Überfahrt, Inselherrschaft,
  Sieg mit einem Volk, Kenner aller Völker (Siege aus beiden Modi zusammen) und Blitzsieg (Runden des Archipels);
  alle anderen Erfolge gibt es nur im klassischen Spiel. Test je Erfolg: `test_achievements_play` in run_tests.gd.
- Einbau von GodotSteam später: GodotSteam als GDExtension (Godot 4.8) nach `addons/godotsteam/` legen,
  `steam_appid.txt` mit der App-ID neben die exe (nur zum Testen, nicht ausliefern), `APP_ID` in steam.gd setzen.
  Sonst ist kein Code nötig.

## Erfolge (Steamworks: Stats & Achievements)

Die Kennung (API-Name) muss in Steamworks genau so angelegt werden. Namen und Beschreibungen auf Deutsch und
Englisch eintragen; Symbole je 256 × 256 px, farbig und grau (gesperrt), im Low-Poly-Stil.

| API-Name | Name (DE) | Name (EN) | Bedingung |
| --- | --- | --- | --- |
| FINISH_GAME | Erste Überfahrt | First Crossing | Eine Partie bis zum Ende spielen |
| FIRST_WIN | Inselherrschaft | Island Rule | Eine Partie gewinnen |
| TUTORIAL | Gelehrig | Quick Learner | Anleitung Teil 1 abschließen |
| TUTORIAL_2 | Meisterschüler | Star Pupil | Anleitung Teil 2 abschließen |
| WIN_HANDELSLIGA | Kaufmannsglück | Merchant's Luck | Mit der Handelsliga gewinnen |
| WIN_BERGVOLK | Aus dem Berg | Out of the Mountain | Mit dem Bergvolk gewinnen |
| WIN_WALDLAEUFER | Pfad durch den Wald | Path Through the Woods | Mit den Waldläufern gewinnen |
| WIN_SEEFAHRERBUND | Herr der Küsten | Lord of the Coasts | Mit dem Seefahrerbund gewinnen |
| ALL_PEOPLES | Kenner aller Völker | Friend of All Peoples | Mit jedem der vier Völker gewinnen |
| FIRST_CITY | Stadtrecht | Town Charter | Erste Stadt bauen |
| ALL_CITIES | Städtebund | League of Cities | Alle eigenen Städte in einer Partie bauen (4, auf großen Brettern 6 bzw. 8) |
| LONGEST_ROAD | Lange Handelsstraße | Long Trade Road | Längsten Handelsweg erringen |
| ROAD_10 | Endlose Wege | Endless Roads | Handelsweg aus 10 Straßen am Stück |
| LARGEST_ARMY | Starke Wache | Strong Guard | Stärkste Wache erringen |
| TRADE_PLAYERS | Handschlag | Handshake | Handel mit einem Mitspieler abschließen |
| HARBOR_2 | Hafenmeister | Harbor Master | Über einen Rohstoffhafen 2:1 tauschen |
| ABILITY | Volksgeist | Spirit of the People | Volksfähigkeit einsetzen |
| STORM | Sturmrufer | Storm Caller | Den Sturm versetzen |
| MONOPOLY_BIG | Marktschreier | Market Crier | Mit einem Handelsmonopol mind. 5 Rohstoffe einsammeln |
| BIG_HARVEST | Reiche Ernte | Rich Harvest | Bei einem Wurf mind. 5 Rohstoffe erhalten |
| BIG_BOARD | Weite See | Open Sea | Auf dem sehr großen Brett gewinnen |
| FAST_WIN | Blitzsieg | Lightning Victory | In höchstens 15 Runden gewinnen |

## Remote Play Together (Online mit Freunden)

Entscheidung Mattis 17.12.: online nur über Steam Remote Play Together, kein eigener Netzcode.
So funktioniert es: Der Gastgeber startet Inselvölker, öffnet das Steam-Overlay (Umschalt+Tab), wählt in der
Freundesliste „Remote Play Together“ und lädt Freunde ein. Die Gäste brauchen das Spiel nicht. Ihre Controller
erscheinen im Spiel als zusätzliche Controller und treten in der Lobby wie lokale Spieler mit einer beliebigen
Taste bei. Tastatur und Maus eines Gasts kommen als Tastatur/Maus des Gastgebers an (darf der Gastgeber pro
Gast erlauben); damit teilt sich der Gast den Tastatur-Platz mit dem Gastgeber, deshalb besser Controller nutzen.

Steamworks-Einstellungen (App-Verwaltung → Steamworks-Einstellungen → Community → Remote Play):
- „Remote Play Together“ aktivieren (Kategorie „Remote Play Together“ erscheint dann im Store).
- „Remote Play on TV“, „Remote Play on Phone“ und „Remote Play on Tablet“ aktivieren (das Spiel ist ganz per
  Controller bedienbar und auf 1280 × 720 lesbar).
- Store-Kategorien setzen: „Shared/Split Screen“, „Local Multi-Player“, „Remote Play Together“, „Full Controller
  Support“.
- Steam Input: „Steam Input standardmäßig aus“ für Xbox/PlayStation/Switch-Controller (Godot erkennt sie
  selbst; sonst sähe jeder Gast-Controller wie ein Xbox-Controller aus). Für Gäste mit „generischen“ Controllern
  bleibt Steam Input zuständig.
- Prüfen vor Veröffentlichung: Partie mit 1 Gastgeber und 2 Gästen über Remote Play (je ein Controller), dazu ein
  Gast mit Tastatur. Erwartung: jeder Gast-Controller bekommt in der Lobby einen eigenen Platz, Zwischenbildschirme
  lassen sich nur mit dem eigenen Controller bestätigen.

## Speicherort und Steam Cloud

- Speicherort (ohne Umlaut, seit 18.12.2026, **nach Veröffentlichung nicht mehr ändern**):
  Windows `%APPDATA%\Inselvoelker`, Linux `~/.local/share/Inselvoelker` (Godot: `user://`, festgelegt in
  `project.godot` mit `custom_user_dir_name`).
- Dateien aus dem früheren Ordner `%APPDATA%\Godot\app_userdata\Inselvölker` kopiert das Spiel beim Start
  (`scripts/platform/user_files.gd`); die alten bleiben liegen.
- Steamworks → Anwendung → Steam Cloud → Auto-Cloud, kein Code nötig. Kontingent-Vorschlag: 1 MB und 20 Dateien
  je Nutzer (ein Spielstand hat höchstens rund 12 KB). Wurzelpfade:

| Wurzel (Root) | Unterordner | Muster | Betriebssystem | Rekursiv |
| --- | --- | --- | --- | --- |
| WinAppDataRoaming | Inselvoelker/saves | slot_*.json | alle | nein |
| WinAppDataRoaming | Inselvoelker | achievements.cfg | alle | nein |
| WinAppDataRoaming | Inselvoelker | statistik.cfg | alle | nein |
| WinAppDataRoaming | Inselvoelker | spielernamen.json | alle | nein |

- Nur falls es einen eigenen Linux-Build gibt: Root-Override WinAppDataRoaming → LinuxXdgDataHome für Linux, gleicher
  Unterordner. Das Steam Deck mit Proton nutzt die Windows-Pfade.
- Nicht in die Cloud: `settings.cfg` (Auflösung und Grafik gehören zum Gerät), `umzug.cfg`, `*.bak`, `*.tmp`, `logs`,
  Shader-Zwischenspeicher. Das Muster `slot_*.json` schließt `.bak` und `.tmp` aus.
- Prüfen vor Veröffentlichung: auf PC A speichern, beenden, auf PC B starten, Spielstand laden. Die Namen der Wurzeln
  im Steamworks-Formular gegenprüfen.

## Windows-Export

- `powershell -ExecutionPolicy Bypass -File tools\export_windows.ps1` (lädt fehlende Exportvorlagen mit
  `-InstallTemplates`, führt vorher die Logiktests aus, `-SkipTests` überspringt sie).
- Ausgabe: `builds/windows/Inselvoelker.exe`, eine Datei mit eingebetteten Daten (ca. 136 MB), nicht im Repo
  (`builds/` steht in `.gitignore`). Version 0.9.0.0 in den Dateieigenschaften.
- Geprüft am 17.12.2026: exe startet ohne Fehler im Log, Hauptmenü erscheint, Sprache folgt der
  Systemsprache (Englisch auf englischem Windows), Versionsnummer unten rechts.

## Release-Prüfung und Steam Deck

- **Komplette Partie im exportierten Spiel:** `builds\windows\Inselvoelker.exe --headless --audio-driver Dummy --
  --qa-autoplay --seed=11` (Release-Vorlagen kennen kein `-s`, daher als versteckte Startoption im Spiel) spielt „Schnelles Spiel“ gegen 3 Computer (den Menschen steuert
  ein Bot über Brett, Aktionsleiste und Fenster), speichert nach Runde 20, lädt über „Spiel laden“ (jüngster Stand) und spielt bis zum
  Sieg. Alles in `user://qa_release`; echte Spielstände, Optionen und Erfolge bleiben unberührt.
  Geprüft am 17.12.2026 mit der Release-exe: gespeichert in Runde 20, geladen mit identischem Stand, Sieg in
  Runde 87, keine ERROR-Zeile im Log.
- **Nur Controller:** `ui_fuzz.tscn -- --pad=xbox|playstation|joycon_r|steamdeck` bedient Hauptmenü, Optionen,
  komplette Anleitung, Lobby (Computer mit X holen), Partie, Pause, Speichern und Laden nur mit Controller 0.
- **Steam Deck:** eigener Controller-Typ `steamdeck` (Name „Steam Deck“, Valve 28de:1205 oder Steams virtueller
  Controller auf SteamOS, `SteamDeck=1`): A/B/X/Y, L1/R1, L2/R2, Menü-Taste. Kleinste Schrift 16 px bei
  1280 × 800 (`UITheme.MIN_FONT`). Bilder aller Bildschirme: `tools/ui_shots.gd` mit `--size=1280x800`,
  Kontaktbogen mit `python tools/kontaktbogen.py <ordner>`.
- **Barrierefreiheit (Optionen → Anzeige, Sprache, Barrierefreiheit):** Schriftgröße 100/115/130 %, Volkssymbole
  auf Figuren (Standard an; Kreis, Dreieck, Raute, Quadrat über Siedlungen, Städten, Straßen), Bewegung reduzieren. Kein
  Bildschirmwackeln und keine Blitze im Spiel. Tastatur frei belegbar (Optionen → Tastenbelegung, mit Zurücksetzen).

## Checkliste: was für den Store noch fehlt

Erledigt im Spiel: Englisch/Deutsch wählbar, Anzeige-Optionen, Abspann mit Lizenzen, Versionsnummer, Erfolge
vorbereitet, Windows-Export (`tools/export_windows.ps1`, Ausgabe nach `builds/windows/`).

Noch offen (Mattis):
- [ ] Steamworks-Partnerkonto anlegen, Steam Direct Gebühr 100 US-$ je App (wird nach 1.000 $ Umsatz erstattet).
- [ ] Steuer- und Bankdaten im Steamworks-Partnerportal (Steuerformular W-8BEN für Deutschland, Identitätsprüfung).
- [ ] App-ID erhalten, in `scripts/platform/steam.gd` (`APP_ID`) eintragen, GodotSteam einbauen.
- [ ] Altersfreigabe: Fragebogen der IARC im Steamworks ausfüllen (kostenlos; erwartbar USK 0 / PEGI 3,
      keine Gewalt, kein Glücksspiel um Geld; der Würfelzufall ist kein Glücksspiel).
- [ ] Store-Seite: Kurzbeschreibung, lange Beschreibung (Entwurf unten), mind. 5 Screenshots (1920 × 1080),
      Kapselbilder (Header 920 × 430, Small 462 × 174, Main 1232 × 706, Vertical 748 × 896, Library 600 × 900,
      Library Hero 3840 × 1240, Logo), Trailer (empfohlen).
- [ ] Erfolge in Steamworks anlegen (Liste oben). Symbole liegen bereit: `store/achievements/<API-Name>.png`
      (farbig) und `<API-Name>_locked.png` (grau), je 256 × 256, Übersicht `store/achievements/kontaktbogen.png`.
- [ ] Steam Cloud einschalten und die Pfade oben eintragen (Abschnitt „Speicherort und Steam Cloud“).
- [ ] Depot hochladen (SteamPipe, `steamcmd` mit `builds/windows/`), Startoption `Inselvoelker.exe`.
- [ ] Systemanforderungen eintragen (Vorschlag: Windows 10 64 Bit, 4 GB RAM, Grafik mit DirectX 12 oder Vulkan,
      1 GB Speicher).
- [ ] KI-Angabe im „Content Survey“, Abschnitt „Generative Artificial Intelligence Content“ (Pflicht, weil Grafik,
      Musik, Töne und Übersetzung mit KI entstanden sind): **Pre-Generated: ja**, **Live-Generated: nein** (das
      Spiel erzeugt zur Laufzeit nichts mit KI; die Computergegner sind normale Spiellogik). Text zum Einfügen:
      Abschnitt „KI-Angabe“ unten. Vor der Build-Prüfung ausfüllen: Manche Antworten lassen sich nach der Freigabe
      nur noch über den Steam-Support ändern.
- [ ] Store-Angaben zur Spielerzahl: zusätzlich zu den Mehrspieler-Kategorien „Single-player“ setzen (ein Mensch
      gegen 2–3 Computer).
- [ ] Datenschutz: Das Spiel sammelt keine Daten (für den Fragebogen „Content Survey“).
- [ ] Preis festlegen (Vorschlag 9,99 €) und regionale Preise übernehmen.
- [ ] „Demnächst verfügbar“-Seite mind. 2 Wochen vor Veröffentlichung live schalten (Pflicht).
- [ ] Build-Prüfung und Store-Prüfung durch Valve (je ca. 3–5 Werktage).
- [ ] Code-Signatur der exe (optional, verhindert SmartScreen-Warnung außerhalb von Steam).
- [x] Eigenes Programmsymbol: `assets/icon/inselvoelker.ico` (16–256 px) als `application/icon` im Exportpreset,
      `icon.png` (512 px) als Projekt- und Fenstersymbol; erzeugt mit `tools/make_achievements.py`.

## KI-Angabe (Entwurf für Steamworks)

Geprüft am 17.12.2026 an Valves Seite
[Content Survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey): Gefragt ist nach KI-Inhalten, die mit
dem Spiel ausgeliefert werden und die Spieler wahrnehmen (Bilder, Ton, Texte, Übersetzung usw.). Effizienzgewinne durch
KI-Werkzeuge in der Entwicklung stehen dort ausdrücklich nicht im Mittelpunkt; Programmcode wird nicht erwähnt. Wir
nennen ihn trotzdem, wie im Abspann. Ob und wie die Antwort auf der Store-Seite erscheint, sagt die Seite nicht. Kurz vor
dem Ausfüllen noch einmal nachlesen. Quelle im Spiel: Optionen → Mitwirkende (`scripts/ui/credits_view.gd`); ändert sich
dort etwas, hier anpassen.

**Pre-Generated (English, zum Einfügen):** The 3D models, card art, portraits, crests, music and some sound effects were
created with generative AI tools during development (Tripo 3D, GPT Image, Nano Banana, ElevenLabs Music, Mirelo and
Kling via Higgsfield) and selected, edited and integrated by the developer. Program code, in-game texts and the English
translation were written with the help of an AI assistant (Claude). The game does not generate any content with AI while
it is running.

**Deutsch (zur Kontrolle):** 3D-Modelle, Kartenbilder, Porträts, Wappen, Musik und ein Teil der Töne entstanden während
der Entwicklung mit generativen KI-Werkzeugen (Tripo 3D, GPT Image, Nano Banana, ElevenLabs Music, Mirelo und Kling über
Higgsfield) und wurden vom Entwickler ausgewählt, bearbeitet und eingebaut. Programmcode, Spieltexte und die englische
Übersetzung entstanden mit Hilfe eines KI-Assistenten (Claude). Während des Spiels erzeugt das Spiel nichts mit KI.

## Store-Texte (Entwurf)

### Deutsch

**Kurzbeschreibung:** Besiedelt eine Insel aus Sechseckfeldern, handelt um Holz, Lehm und Erz und führt euer
Volk zum Sieg: ein gemütliches Brettspiel, allein gegen Computergegner oder mit bis zu vier Spielern an einem Bildschirm.

**Beschreibung:**
Inselvölker ist ein Aufbau- und Handelsspiel für gemütliche Abende auf dem Sofa. Jede Partie beginnt auf einer
neuen, zufällig erzeugten Insel. Ihr baut Siedlungen, Straßen und Städte, würfelt um Erträge und handelt mit
euren Mitspielern. Wer zuerst 10 Siegpunkte hat (auf den größeren Inseln 15 oder 20), gewinnt.

- Vier Völker mit eigener Stärke, eigener Schwäche und einer aufladbaren Fähigkeit: Handelsliga, Bergvolk,
  Waldläufer und Seefahrerbund.
- Allein spielen: gegen zwei oder drei Computergegner in den Stufen Leicht, Mittel und Schwer.
- Zusammen spielen: bis zu vier Spieler an einem Bildschirm, Computer füllen freie Plätze auf. Jeder nimmt seinen
  eigenen Controller (auch ein einzelner Joy-Con reicht), oder ihr teilt euch einen. Tastatur und Maus gehen auch.
- Online mit Freunden über Steam Remote Play Together.
- Offene oder verdeckte Rohstoffe, Entwicklungskarten, Häfen, der Sturm und drei Brettgrößen.
- Eine Anleitung in zwei Teilen erklärt alles Schritt für Schritt.
- Warmes Low-Poly-Brett im Holzspielzeug-Look, ruhige Musik.

### English

**Short description:** Settle an island of hex tiles, trade wood, clay and ore, and lead your people to
victory: a cozy board game to play solo against the computer or with up to four players on one screen.

**Description:**
Island Peoples (Inselvölker) is a building and trading game for cozy evenings on the couch. Every match starts on a
new, randomly generated island. Build settlements, roads and cities, roll for resources and trade with the
other players. The first to reach 10 victory points (15 or 20 on the larger islands) wins.

- Four peoples, each with its own strength, weakness and a rechargeable ability: Trade League, Highlanders,
  Rangers and Seafarers.
- Play solo against two or three computer opponents on easy, medium or hard.
- Play together: up to four players on one screen, with computer opponents filling the empty seats. Everyone uses
  their own controller (a single Joy-Con is enough), or you share one. Keyboard and mouse work too.
- Play online with friends via Steam Remote Play Together.
- Open or hidden resources, development cards, harbors, the storm and three board sizes.
- A two-part tutorial explains everything step by step.
- Warm low-poly board with a wooden toy look and calm music.
