# Online-Spiel

Mattis (18.12.2026): „Baue es trotzdem ein und mache es besser und sicherer als die Steam-Verbindung.“
Damit gilt die alte Regel „Online nur über Steam Remote Play Together, kein eigener Netzcode“ nicht mehr.
Steam Remote Play Together funktioniert weiterhin (docs/steam.md); das eigene Online-Spiel kommt dazu.

## Stand

| Schritt | Inhalt | Stand |
| --- | --- | --- |
| 1 | Netzwerkschicht, Protokoll, Regelprüfung am Host, Tests | fertig |
| 2 | Hauptmenü und Lobby („Online hosten“, „Online beitreten“) | fertig |
| 3 | Ganzer Spielablauf mit Animationen bei allen | fertig |
| 4 | Wiederverbinden im Spiel, Computer als Vertretung, Feinschliff | fertig; „Online spielen“ steht im Hauptmenü |

Nur der klassische Modus. **Archipel online ist der nächste Schritt danach** und noch nicht gebaut.

## Grundsatz: Der Host entscheidet alles

- Der Host führt die echte Partie mit dem Regelkern (`scripts/core/game.gd`), genau wie im lokalen Spiel.
- Ein Gast schickt nur **Wünsche** („ich möchte hier eine Straße bauen“). Der Host prüft jeden Wunsch:
  Ist die Nachricht richtig geformt? Ist dieser Gast gerade dran? Erlaubt der Regelkern die Aktion (Kosten,
  Bauplatz, Phase)? Sonst wird der Wunsch verworfen und nichts ändert sich (`scripts/net/net_rules.gd`).
- Ein Gast rechnet nie selbst Regeln oder Zufall aus. Würfel, gezogene Karten und Diebstähle kommen vom Host.
- Jeder Gast bekommt nur **seine Sicht** (`scripts/net/net_view.gd`):
  - nie den Zufallsgenerator (also keine künftigen Würfe),
  - nie die Reihenfolge des Entwicklungskarten-Stapels,
  - fremde Entwicklungskarten nur als Anzahl,
  - bei „Rohstoffe offen: aus“ fremde Rohstoffe nur als Kartenzahl,
  - nach Spielende ist alles offen (Siegtafel).

Ein veränderter Spiel-Client kann deshalb weder schummeln noch in fremde Karten schauen: Was er nicht sehen
darf, wird gar nicht erst verschickt.

## Verbindung: Warum ENet mit DTLS

Gewählt: **ENet über DTLS** (in Godot eingebaut), direkt von Gast zu Host, **ohne Server**.

| Möglichkeit | Urteil |
| --- | --- |
| ENet + DTLS, direkt | gewählt: eingebaut, verschlüsselt, kein Server, keine Kosten, wenig Code |
| WebRTC | braucht für den Verbindungsaufbau immer einen eigenen Vermittlungs-Server (Signalisierung) und eine Zusatzbibliothek je Plattform; das wäre ein eigener Server, den wir ohne Rückfrage nicht betreiben |
| Steam-Netzwerk (Relay) | ginge erst mit Steam-Seite und App-ID, bindet an Steam; kann später dazukommen |
| Eigener Relay-Server | kostet Geld und Pflege – nicht ohne Entscheidung |

Folge der Wahl: Der Host muss von außen erreichbar sein. Das Spiel versucht die Portfreigabe automatisch
(UPnP, Schritt 2) und zeigt sonst, was zu tun ist (Port 24680, UDP, im Router freigeben). Im selben WLAN
oder LAN geht es immer ohne Freigabe.

### Erreichbarkeit des Hosts (`scripts/net/online_session.gd`)

Beim Hosten läuft im Hintergrund:

1. **UPnP:** Das Spiel bittet den Router, den Port freizugeben, und fragt ihn nach der öffentlichen Adresse.
   Klappt das, gilt der Code sofort über das Internet. Beim Schließen der Lobby wird die Freigabe entfernt.
2. **Klappt UPnP nicht:** Das Spiel erfragt nur noch die öffentliche Adresse – eine einzelne STUN-Anfrage an
   einen kostenlosen öffentlichen Server (`stun.l.google.com`), ohne Spieldaten. Die Tafel in der Lobby sagt
   dann, was zu tun ist: im Router Port 24680 (UDP) an diesen Rechner weiterleiten; danach gilt der Code.
3. **Immer:** ein zweiter Code für Mitspieler im selben WLAN/LAN, der ohne jede Freigabe geht.

Die Tafel steht in der Lobby an Stelle der Überschrift; der Code liegt gleich in der Zwischenablage.
Ist der erste Port belegt (zwei Hosts an einem Rechner), nimmt das Spiel den nächsten freien (bis 24687).

### Lobby

Die gewohnte Lobby (`scripts/ui/lobby.gd`): Beim Host sitzen Gäste als eigene Plätze („Online“) zwischen
lokalen Spielern und Computern. Ein Gast sieht dieselbe Lobby als Spiegel; seine Eingaben gehen als Befehl
an den Host (`left`, `right`, `accept`, `back`, `pick`) und gelten nur für seinen eigenen Platz. Computer
holen, Brett, Tempo und Start bleiben beim Host. Sind alle Plätze voll, macht ein Computer einem Gast Platz.
Ein Rechner eines Gastes stellt einen Spieler; mehrere lokale Spieler sitzen beim Host.

### Die Partie am Bildschirm (`scripts/game/game_screen.gd`)

Host und Gast benutzen denselben Spielbildschirm wie das lokale Spiel. Ein Platz mit `"net": true` gehört
einem Mitspieler an einem anderen Rechner: Für den Bildschirm verhält er sich wie ein Computerplatz (kein
Abdeckbild, keine Eingabe, Karten verdeckt), nur kommen seine Züge aus dem Netz.

- **Host:** Wartet der Bildschirm auf einen Gast (Zustand `net`), lässt er dessen Wunsch durch
  (`net_gate`), führt ihn über die Regelprüfung aus (`net_apply`) und zeigt ein Banner. Läuft gerade eine
  Animation, wartet der Wunsch (höchstens 20 Sekunden). Würfeln löst am Host den normalen Wurf aus; die
  Augen gehen sofort an alle, gewertet wird bei der Landung.
- **Gast:** Sein Spiel ist ein Spiegel (`NetGame`). Eigene Eingaben gehen als Wunsch an den Host und der
  Bildschirm wartet auf die Antwort. Schritte des Hosts liegen in einer Warteschlange und werden einer nach
  dem anderen übernommen, sobald hier nichts mehr abläuft (`_net_pump`): So laufen Würfel, Ertrag und
  Banner überall in derselben Reihenfolge.
- **Abwerfen nach einer 7:** alle gleichzeitig. Wer am Host sitzt, wirft zuerst ab, dann die Computer;
  Gäste können jederzeit abwerfen.
- **Speichern:** nur der Host (wie gewohnt automatisch nach jedem Zug). Ein geladener Online-Spielstand
  geht an einem Gerät weiter; Plätze der Gäste werden beim Laden Controllern zugeteilt.
- **Nach dem Spiel:** „Zur Lobby“ beim Host holt alle Gäste zurück in die Lobby.

### Abbruch und Wiederverbinden

- Reißt die Verbindung eines Gastes ab (oder geht er ins Hauptmenü), bleibt sein Platz reserviert. Der
  Host zeigt „… ist getrennt – der Computer übernimmt“, und der Computer spielt den Platz weiter
  (`GameScreen.net_away`). Die anderen Gäste bekommen denselben Hinweis.
- Der Gast versucht es 90 Sekunden lang alle 3 Sekunden von selbst neu (`OnlineSession`, mit seiner
  geheimen Kennung). Klappt es, bekommt er den aktuellen Stand und sitzt wieder auf seinem Platz; der
  Computer gibt ab, sobald sein laufender Schritt fertig ist (`net_back`). Ein Fremder mit dem richtigen
  Code, aber ohne Kennung bekommt den Platz nicht.
- Beendet der Host das Spiel, erfahren die Gäste den Grund sofort („Der Host hat das Spiel beendet.“)
  und landen in der Code-Eingabe. Fällt der Host ohne Abschied aus, endet die Partie für die Gäste nach
  den 90 Sekunden; der Host hat den Spielstand.
- Im Spielstand bleibt ein vertretener Platz ein Mensch.

## Offene Punkte

- **Archipel online** ist der nächste Schritt (eigener Bildschirm, eigene Regeln).
- Ein gespeicherter Online-Spielstand lässt sich noch nicht wieder online fortsetzen (nur an einem Gerät).
- Ein Rechner eines Gastes stellt einen Spieler. Nur IPv4.
- Ohne UPnP muss der Host den Port im Router von Hand freigeben; einen Vermittlungsserver gibt es
  bewusst nicht (kein eigener oder bezahlter Server ohne Rückfrage). Der öffentliche STUN-Server wird nur
  gefragt, um die eigene Internet-Adresse für den Code zu erfahren.
- Der äußere DTLS-Schlüssel ist fest im Spiel; die Echtheit kommt aus dem Einladungscode (siehe Sicherheit).

## Der Einladungscode

24 Zeichen in sechs Vierergruppen, z. B. `60N8-C4HR-J1A2-…`. Er enthält die Adresse des Hosts, den Port
und ein zufälliges Geheimnis (64 Bit), dazu eine Prüfziffer gegen Tippfehler. Zeichen, die man verwechselt
(O/0, I/L/1), werden bei der Eingabe automatisch richtig gelesen; kein U. Eingabe auch per Controller.

Der Code ist Adresse und Passwort zugleich: Wer ihn nicht hat, kommt nicht hinein. Jede Lobby bekommt ein
neues Geheimnis; ein alter Code gilt nicht mehr.

## Sicherheit im Einzelnen

1. **Zwei Schichten Verschlüsselung.**
   - Außen DTLS (verschlüsseltes UDP) mit wechselnden Sitzungsschlüsseln.
   - Innen eine eigene Sitzung aus dem Einladungscode (`scripts/net/net_crypto.gd`): Aus dem Geheimnis wird ein
     Schlüssel gestreckt (20.000 Runden SHA-256), je Verbindung und Richtung mit frischen Zufallswerten
     abgeleitet; jede Nachricht ist mit AES-256 verschlüsselt und mit HMAC-SHA-256 signiert, mit laufender
     Nummer gegen Wiederholung und Vertauschen.
   - Ehrlich gesagt: Das DTLS-Zertifikat ist für alle Spieler gleich und liegt offen im Code
     (`scripts/net/net_transport.gd`), weil Godot ein frisch erzeugtes Zertifikat beim Gast nicht annimmt und
     in den Code kein Zertifikat passt. DTLS allein beweist also nicht, wer der Host ist. Das beweist die innere
     Schicht: Nur wer den Einladungscode kennt, kann Nachrichten lesen oder gültige erzeugen. Ein Angreifer
     in der Leitung sieht nur Datenmüll und kann nichts einschleusen.
2. **Keine Objekte, kein Code über das Netz.** Nachrichten sind schlichtes JSON aus Zahlen, Text, Listen und
   Wörterbüchern. Kein `bytes_to_var`, kein `str_to_var`. Tiefe und Größe sind begrenzt.
3. **Größenlimit:** Gast → Host höchstens 2 KB je Nachricht, Host → Gast höchstens 512 KB.
4. **Ratenlimit:** je Gast 60 Nachrichten auf einmal, dauerhaft 30 je Sekunde; wer mehr schickt, wird getrennt.
5. **Strenge Formprüfung** jeder Gast-Nachricht (`scripts/net/net_proto.gd`): nur bekannte Arten und Aktionen,
   jedes Feld mit Typ und Bereich. Eine verformte Nachricht trennt die Verbindung sofort.
6. **Zeitlimits:** 10 s für den Verbindungsaufbau, 8 s für die Anmeldung; ein Wunsch wartet höchstens 20 s.
7. **Sperre:** Nach 5 falschen Codes von einer Adresse nimmt der Host von dort 60 s nichts mehr an.
8. **Wiederverbinden:** Jeder Gast bekommt beim Beitritt eine geheime Kennung. Reißt die Verbindung ab,
   bleibt sein Platz reserviert; nur mit Code **und** Kennung kommt er auf seinen Platz zurück. Ein Fremder
   mit dem Code allein kann den Platz nicht übernehmen.
9. **Auch der Gast prüft:** Passt eine Nachricht des Hosts nicht zur Partie, trennt der Gast.

Im Vergleich zu Steam Remote Play Together: Dort wird das Bild des Hosts gestreamt, jeder Mitspieler sieht
denselben Bildschirm (also auch fremde Karten bei „Rohstoffe verdeckt“) und steuert den Rechner des Hosts
mit. Hier hat jeder sein eigenes scharfes Bild, eigene Karten, und kann nur gültige Spielzüge schicken.

## Aufbau im Code

| Datei | Aufgabe |
| --- | --- |
| `scripts/net/net_code.gd` | Einladungscode bauen und lesen |
| `scripts/net/net_crypto.gd` | Schlüssel aus dem Code, Verschlüsseln und Signieren |
| `scripts/net/net_proto.gd` | Nachrichtenformat, Grenzen, Formprüfung |
| `scripts/net/net_transport.gd` | festes DTLS-Schlüsselpaar (siehe oben) |
| `scripts/net/net_link.gd` | Verbindung, Anmeldung, Limits, Sperre |
| `scripts/net/net_view.gd` | Sicht eines Platzes (was verschickt werden darf) |
| `scripts/net/net_rules.gd` | Wunsch prüfen und auf die echte Partie anwenden |
| `scripts/net/net_host.gd` | Host: Gäste, Plätze, Ereignisse verteilen, Wiederverbinden |
| `scripts/game/recap.gd` | Merkliste „Seit deinem Zug“ je Platz; der Host schickt sie beim Wiederverbinden mit (nur dem eigenen Platz, gefiltert mit `net_view.gd`) |
| `scripts/net/net_game.gd` | Partie beim Gast: Spiegel, jede Aktion wird zum Wunsch |
| `scripts/net/net_client.gd` | Gast: verbinden, Spiegel aktuell halten |
| `scripts/net/online_session.gd` | Sitzung von Lobby bis Ende: Portfreigabe, Codes, Lobby-Abgleich |
| `scripts/ui/code_entry.gd` | Code-Eingabe (Controller, Maus, Tastatur, Einfügen) |
| `scripts/ui/online_banner.gd` | Tafel mit Code und Erreichbarkeit in der Lobby |

## Tests

`godot --headless --audio-driver Dummy --path . -s res://tests/net_test.gd`

`godot --headless --audio-driver Dummy --path . res://tests/online_test.tscn` (Menü, Code-Eingabe, Lobby mit echtem Hauptprogramm)

`godot --headless --audio-driver Dummy --path . res://tests/online_game_test.tscn` (zwei Instanzen des Spiels:
Der Test startet einen zweiten Prozess als Gast; beide spielen mit Lobby und Spielbildschirm eine ganze Partie.
Der Gast verliert unterwegs einmal die Verbindung, der Computer vertritt ihn, er kommt von selbst zurück.
Mit Fenster und `-- --shots=ORDNER` speichert der Test Bilder beider Seiten.)

Host und Gast laufen über echte, verschlüsselte Verbindungen auf 127.0.0.1:

- Code, Verschlüsselung (Wiederholung, Veränderung, falscher Code), Nachrichtenformat
- Sicht: keine fremden Karten, kein Zufall
- Regelprüfung: nicht am Zug, zu wenig Rohstoffe, fremdes Angebot annehmen, falsch abwerfen …
- falscher Code, Sperre nach vielen Versuchen, kein Host erreichbar
- verformte Nachrichten, Nachrichtenflut, zu große Pakete: getrennt, Zustand unverändert
- **ganze Partie** über das Netz: drei Computer am Host, der Gast spielt über das Netz mit
- **Abbruch und Wiederverbinden** mitten in der Partie, Fremder ohne Kennung wird abgewiesen
