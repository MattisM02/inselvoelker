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
| 5 | Kurzer Code, Verbindung ohne Router-Einstellung (Treffpunkt + Lochstanzen) | fertig |

## So läuft es für Spieler

Mattis (19.12.2026): „Baue es so, dass Spieler nichts einstellen müssen und so, dass es einfach ist.“

1. Der Gastgeber wählt „Online hosten“. Oben steht **ein** Code aus 16 Zeichen (z. B. `GPF3-F306-26XD-TNHR`);
   er liegt schon in der Zwischenablage.
2. Der Freund wählt „Online beitreten“ und gibt den Code ein (oder fügt ihn ein).
3. „Verbinde …“ – nach ein bis zwei Sekunden sitzt er in der Lobby.

Kein Antwort-Code, kein Router, keine Adresse, kein Konto. Derselbe Code gilt im eigenen WLAN und über das Internet.

Beide Spiele gehen online: Der Gastgeber wählt in der Lobby mit ◀ ▶ das Brett und – nach den Brettgrößen –
den Modus **Archipel**. Die Gäste sehen die Wahl sofort. Wie das Archipel über die Leitung läuft, steht im
Abschnitt „Archipel online“.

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

ENet mit DTLS bleibt die Verbindung. Neu ist, wie Gast und Host zueinander finden: nicht mehr über eine
Portfreigabe am Router, sondern über einen Treffpunkt und „Lochstanzen“.

### Finden und Verbinden ohne Router-Einstellung

Das Problem: Hinter einem Heimrouter ist ein Rechner von außen nicht erreichbar, solange er nicht selbst
zuerst nach außen gesendet hat. Die automatische Portfreigabe (UPnP) ist bei vielen Routern abgeschaltet –
bei der FRITZ!Box z. B., solange „Selbstständige Portfreigaben“ nicht erlaubt sind.

Die Lösung in vier Schritten (alles im Hintergrund, der Spieler sieht nur „Verbinde …“):

1. **Eigene Adresse erfahren.** Jede Seite fragt zwei öffentliche STUN-Server, unter welcher Adresse und
   welchem Port das Internet sie gerade sieht (`scripts/net/net_punch.gd`). Dazu kommen die Adressen im
   eigenen Netz und, falls vorhanden, die IPv6-Adresse.
2. **Adressen tauschen am Treffpunkt.** Aus dem Code folgt ein zufällig aussehender Name. Unter diesem Namen
   legen beide Seiten bei einem öffentlichen Vermittlungsdienst eine kurze, verschlüsselte Nachricht mit ihren
   Adressen ab (`scripts/net/net_meet.gd`, `scripts/net/net_board.gd`). Gleichzeitig ruft der Gast im
   eigenen Netz nach dem Host (Rundruf); dort geht es auch ganz ohne Internet.
3. **Lochstanzen.** Beide schicken sich gleichzeitig kleine, signierte Pakete an alle Adressen der anderen
   Seite. Weil jede Seite zuerst selbst sendet, lassen beide Router die Pakete der anderen als „Antwort“
   herein. Der erste Weg, der in beide Richtungen steht, gewinnt (eigenes Netz, IPv4 oder IPv6).
4. **Die gewohnte Verbindung darüber.** Über diesen Weg läuft ENet mit DTLS wie bisher, Ende zu Ende zwischen
   Gast und Host. Das Spiel reicht die Pakete dazu unverändert zwischen dem gestanzten Weg und einem
   Anschluss am eigenen Rechner (127.0.0.1) durch; für den Rest des Spiels sieht es aus wie eine gewöhnliche
   Verbindung.

Klappt das Lochstanzen nicht, versucht der Gast von selbst noch den alten direkten Weg, falls der Host seinen
Port offen hat (UPnP hat geklappt oder der Port ist von Hand freigegeben). Erst danach kommt eine Meldung.

### Welche Dienste das Spiel benutzt

| Dienst | Wofür | Was er sieht | Bedingungen |
| --- | --- | --- | --- |
| `ntfy.sh` (Vermittlungsdienst, quelloffen) | Treffpunkt: kurze Nachrichten weiterreichen | Internetadresse des Absenders (wie jede Webseite), einen zufälligen Namen, verschlüsselte Nachrichten. Keine Namen, keine Mailadresse, keine Spielinhalte, keine lesbaren Adressen. Die Nachrichten werden nicht gespeichert (`X-Cache: no`) | Nutzung ohne Konto ausdrücklich erlaubt, innerhalb der Grenzen je Anschluss (250 Nachrichten am Tag; ein Beitritt braucht 2–8). Kein Verbot, den Dienst aus einem Programm zu nutzen; keine Zusage zur Verfügbarkeit („best effort“) |
| `stun.cloudflare.com`, `stun.l.google.com` (STUN) | eigene Adresse erfahren | eine leere Anfrage und die Internetadresse des Absenders | Cloudflare: laut eigener Dokumentation kostenlos und unbegrenzt. Google: seit Jahren öffentlich, aber ohne schriftliche Zusage |

Geprüft und **nicht** eingebaut:

- Öffentliche MQTT-Server (HiveMQ, EMQX, Mosquitto): von den Betreibern nur zum Ausprobieren gedacht, nicht
  für fertige Produkte.
- Weitere ntfy-Server von Vereinen und Privatleuten (z. B. adminForge): technisch gleich, aber ohne
  Bedingungen, die den Einbau in ein verkauftes Spiel erlauben. Erst nach Rückfrage beim Betreiber eintragen
  (`OnlineSession.meet_servers`; alle eingetragenen Dienste werden gleichzeitig benutzt).
- BitTorrent-Netz (DHT, Tracker): Dort stünden die Adressen der Spieler lesbar.
- NAT-PMP/PCP: brächte wie UPnP nur dort etwas, wo der Router es erlaubt; UPnP bleibt als Ersatzweg.

Fällt `ntfy.sh` aus, gilt der Code nur noch im eigenen WLAN; die Tafel sagt das und zeigt, falls UPnP
geklappt hat, den alten langen Code als Ersatz.

**Empfehlung vor dem Verkauf auf Steam** (nicht gebaut, braucht eine Entscheidung): Ein Spiel mit vielen
Spielern sollte sich nicht auf einen fremden, kostenlosen Dienst ohne Zusage verlassen. Möglichkeiten:
ein eigener kleiner ntfy-Server (dieselbe Software, wenige Euro im Monat; im Spiel nur eine Adresse ändern),
ein bezahlter Tarif bei ntfy.sh, oder das Steam-Netz (Steam Datagram Relay: kostenlos für Steam-Spiele,
leitet auch dort weiter, wo Lochstanzen nicht geht; braucht die Steam-Seite, eine Zusatzbibliothek und
bindet das Online-Spiel an Steam).

### Bei welchen Anschlüssen es klappt – und bei welchen nicht

| Anschluss | Ergebnis |
| --- | --- |
| Übliche Heimrouter auf beiden Seiten (FRITZ!Box, Speedport, Kabelrouter …) | klappt |
| Beide im selben WLAN/LAN | klappt, auch ohne Internet |
| Anschluss hinter dem Netz des Anbieters (DS-Lite, Kabel, viele Glasfaser-Tarife), wenn der Anbieter Ports nicht je Ziel wechselt | klappt |
| Eine Seite mit „strengem“ Netz (wechselt den Port je Ziel: Handy-Hotspot im Mobilfunk, manche Firmen-, Hotel- und Uni-Netze), andere Seite mit offenem Router oder offenem Port | klappt |
| Eine Seite streng, die andere ein üblicher Heimrouter | klappt **nicht** über IPv4 – wohl aber, wenn beide IPv6 haben |
| Beide Seiten streng und nicht beide mit IPv6 | klappt **nicht** |
| Netze, die UDP ganz sperren (manche Firmen-Firewalls) | klappt **nicht** |

Für die Fälle, die nicht gehen, bräuchte es einen Server, der alle Daten weiterleitet (Relay) – das gibt es
bewusst nicht (kostet Geld, siehe Empfehlung). Der Gast liest dann: „Zwischen euren Internetanschlüssen klappt
die direkte Verbindung nicht – versucht einen anderen Anschluss oder Steam Remote Play Together.“ Rollen
tauschen hilft in diesen Fällen nicht: Beide Seiten stanzen ohnehin gleichzeitig in beide Richtungen.

### Windows-Firewall

Für das Lochstanzen ist die Erlaubnis der Windows-Firewall **nicht nötig**: Die Anschlüsse dafür werden ohne
festen Port geöffnet und senden zuerst selbst; was zurückkommt, ist Antwort und geht durch. Die Abfrage
erscheint beim ersten Hosten trotzdem noch, weil der Host weiterhin auf seinem festen Port lauscht (langer
Code, Rundruf im eigenen Netz). Lehnt man sie ab, klappt der Beitritt mit dem kurzen Code über das Internet
trotzdem; nur der Rundruf im eigenen Netz und der lange Code brauchen sie. Gemessen ist das nicht (dafür
wäre ein frischer Rechner nötig), es folgt aus der Arbeitsweise der Firewall.

### Erreichbarkeit des Hosts (`scripts/net/online_session.gd`)

Beim Hosten läuft im Hintergrund:

1. **Treffpunkt:** zuhören beim Vermittlungsdienst und auf den Rundruf im eigenen Netz (UDP 24670 + Nummer
   des Spielports). Meldet sich ein Gast, beginnt für ihn ein Verbindungsversuch (höchstens 8 gleichzeitig).
2. **UPnP als Ersatzweg:** wie bisher; klappt es, kennt der Host seine öffentliche Adresse und gibt sie Gästen
   als letzten Ausweg mit. Beim Schließen der Lobby wird die Freigabe entfernt.

Die Tafel in der Lobby zeigt den Code und eine Zeile dazu: „wird gerade freigeschaltet …“, „Gib den Code
deinen Mitspielern – mehr ist nicht nötig.“ oder, ohne Treffpunkt, dass der Code gerade nur im selben WLAN
gilt. Ist der erste Port belegt (zwei Hosts an einem Rechner), nimmt das Spiel den nächsten freien (bis 24687).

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

- Wiederverbinden mit dem kurzen Code heißt: neuer Verbindungsversuch über den Treffpunkt (die Adresse des
  Gastes kann sich geändert haben). Der Host hört dafür die ganze Partie über zu.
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

- Archipel online: Der Host speichert auf einem eigenen Platz (`partie_online.json`), der Spielstand vom Tisch bleibt unberührt. Fortsetzen über „Online-Archipel fortsetzen“ in der Moduswahl, an einem Gerät; Gäste speichern nicht.
- Ein gespeicherter Online-Spielstand lässt sich noch nicht wieder online fortsetzen (nur an einem Gerät).
- Ein Rechner eines Gastes stellt einen Spieler.
- Über das Internet ist nur der Ablauf mit nachgebauten Routern getestet und ein Echtlauf mit den
  öffentlichen Diensten an **einem** Anschluss; ein Test zwischen zwei verschiedenen Anschlüssen steht aus.
- Es gibt keinen Server, der Daten weiterleitet: Bei den oben genannten strengen Anschlüssen klappt es nicht.
- Der Treffpunkt hängt an einem fremden, kostenlosen Dienst (siehe Empfehlung oben).
- Der äußere DTLS-Schlüssel ist fest im Spiel; die Echtheit kommt aus dem Einladungscode (siehe Sicherheit).

## Archipel online

Mattis 20.12.2026: Das Archipel soll auch online gehen, im selben Umfang wie das klassische Spiel. Finden,
Verbinden, Lobby, Wiederverbinden und die Sicherheit der Leitung sind dieselben; neu ist nur, was über die
Leitung geht. Weil sich die Archipel-Regeln oft ändern, ist **keine Regel einzeln verdrahtet**:

- **Aktionen allgemein** (`scripts/net/net_archipel.gd`): Eine Methode des Regelkerns `AGame` ist genau dann
  eine Aktion für die Leitung, wenn es zu ihr eine Prüfung `can_<name>` oder einen Hinderungsgrund `<name>_block` gibt – dazu eine kurze feste Liste
  (würfeln, Sturm versetzen, Zug beenden, Schiff zuweisen, Herstellung zurücknehmen). Eine neue Regel mit
  `can_…` geht damit von selbst online. Der Host prüft jeden Wunsch, bevor der Kern ihn sieht: Name bekannt,
  Zahl und Art der Angaben, jeder Zahlenwert im Bereich seiner Angabe (Platz, Ecke, Kante, Feld, Ware …),
  der Absender ist am Zug und nennt sich selbst. Ein Beleg (für „Herstellung zurücknehmen“) gilt nur, wenn
  der Host genau diesen Beleg in diesem Zug selbst ausgestellt hat. Danach entscheidet der Regelkern.
  Der direkte Tausch `player_trade`, gezinkte Würfel und alles ohne `can_…` sind von außen nicht erreichbar.
- **Zustand allgemein:** Nach jedem Schritt geht der ganze sichtbare Stand hinaus – alle Felder des
  Regelkerns außer Karte, Zufall, Seed und Regeltabellen, gepackt etwa 1,5–3 KB. Neue Felder gehen von selbst mit.
- **Nebel:** Der Gast bekommt nie den Seed und baut seine Karte aus der öffentlichen Vorlage (Lage der Inseln).
  Gelände und Zahl eines Feldes kommen erst, wenn es aufgedeckt ist; der Handelshafen erst, wenn er entdeckt
  ist. Vorräte und Bauten sind im Archipel für alle offen, wie am Tisch.
- **Der Gast** hat einen Spiegel des Regelkerns: dieselben Abfragen (was darf ich bauen, was kostet es), aber
  jede Aktion fragt den Host und wartet kurz auf dessen Antwort. So läuft der ganze Archipel-Bildschirm
  (Werkbank, Seekarte, Sturm, „Seit deinem Zug“, Siegtafel, Spielgeschwindigkeit) unverändert auch beim Gast.
- **Handel zwischen Spielern** läuft über einen Handelstisch am Host (`scripts/archipel/a_net_desk.gd`):
  Angebot, Antwort, Gegenangebot und Rückzug sind eigene Wünsche. Der Tisch fragt die Mitspieler der Reihe
  nach, Computer antworten selbst, ein Gegenangebot lässt sich nur annehmen, wenn es wirklich so gemacht wurde.
- **Abbruch:** Fällt ein Gast aus, spielt am Host der Computer für seinen Platz; kommt er zurück, bekommt er
  den Stand, „Seit deinem Zug“ und seine Zahlen für die Siegtafel neu und spielt selbst weiter.
- Mehrere Spieler am Gerät des Gastgebers gehen wie im klassischen Spiel; ein Gast stellt einen Spieler.

Tests: `tests/archipel_net_test.gd` (Leitung: Aktionen, Zustand, Nebel, falsche Eingaben, Handelstisch, ganze
Partie, Wiederverbinden) und `tests/archipel_online_test.tscn` (zwei echte Instanzen des Spiels mit Lobby,
Handel in beide Richtungen, Abbruch mitten im Zug und Siegtafel auf beiden Seiten).

## Der Einladungscode

**Der kurze Code:** 16 Zeichen in vier Vierergruppen, z. B. `GPF3-F306-26XD-TNHR`. Er enthält nur ein
zufälliges Geheimnis (64 Bit, so viel wie bisher) und eine Prüfung gegen Tippfehler (16 Bit: Von 65.536
Tippfehlern rutscht im Schnitt einer durch; ein einzelnes falsches Zeichen fällt praktisch immer sofort auf).
Keine Adresse: Die tauschen beide Seiten am Treffpunkt. Zeichen, die man verwechselt (O/0, I/L/1), werden bei
der Eingabe automatisch richtig gelesen; kein U. Eingabe auch per Controller.

Zwölf Zeichen wären möglich, aber nur mit einem kleineren Geheimnis oder ohne brauchbare Tippfehler-Prüfung;
darum 16.

**Der lange Code** (24 Zeichen, mit Adresse und Port des Hosts) gilt weiter und wird bei der Eingabe an der
Länge erkannt. Er dient als Ersatz, wenn der Treffpunkt ausfällt. Seine Prüfung hat jetzt ebenfalls 16 Bit
(vorher 8: rund jeder 250. Tippfehler rutschte durch); dafür steht der Port als Abstand zu 24680 im Code.

Der Code ist das Passwort: Wer ihn nicht hat, kommt nicht hinein. Jede Lobby bekommt ein neues Geheimnis;
schließt der Host die Lobby, gilt der Code nicht mehr. Ein gültig aussehender Code, unter dem kein Spiel
offen ist, endet nach rund zehn Sekunden mit „Der Code stimmt nicht oder das Spiel ist nicht mehr offen.“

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
8. **Treffpunkt und Lochstanzen** (`net_meet.gd`, `net_punch.gd`):
   - Name des Treffpunkts und alle Schlüssel dafür kommen aus dem Geheimnis des Codes, gestreckt mit rund
     33.000 Runden SHA-256 (etwas mehr als bei der Sitzung selbst).
   - Die Nachrichten mit den Adressen sind mit AES-256 verschlüsselt und mit HMAC-SHA-256 signiert, getrennt
     nach Richtung. Der Dienst und jeder Mitleser sehen nur Datenmüll; eine fremde oder veränderte Nachricht
     wird verworfen.
   - Jedes Paket beim Lochstanzen trägt eine Signatur aus dem Code und der Kennung des Versuchs. Ohne Code
     antwortet das Spiel auf nichts, und es reicht nur Pakete von genau der Gegenstelle weiter, mit der das
     Lochstanzen geklappt hat.
   - Danach gilt alles Bisherige unverändert: DTLS, Sitzung aus dem Code, Formprüfung, Größen- und Ratenlimit.
     Wer am Treffpunkt mitliest oder stört, kann einen Beitritt höchstens verhindern, nie mitspielen oder mitlesen.
   - Die Sperre nach falschen Codes zählt je Adresse; über den gestanzten Weg kommt ohnehin nur an, wer den
     Code schon hat.
9. **Wiederverbinden:** Jeder Gast bekommt beim Beitritt eine geheime Kennung. Reißt die Verbindung ab,
   bleibt sein Platz reserviert; nur mit Code **und** Kennung kommt er auf seinen Platz zurück. Ein Fremder
   mit dem Code allein kann den Platz nicht übernehmen.
10. **Auch der Gast prüft:** Passt eine Nachricht des Hosts nicht zur Partie, trennt der Gast.

Im Vergleich zu Steam Remote Play Together: Dort wird das Bild des Hosts gestreamt, jeder Mitspieler sieht
denselben Bildschirm (also auch fremde Karten bei „Rohstoffe verdeckt“) und steuert den Rechner des Hosts
mit. Hier hat jeder sein eigenes scharfes Bild, eigene Karten, und kann nur gültige Spielzüge schicken.

## Aufbau im Code

| Datei | Aufgabe |
| --- | --- |
| `scripts/net/net_code.gd` | Einladungscode (kurz und lang) bauen und lesen |
| `scripts/net/net_meet.gd` | Treffpunkt: Schlüssel aus dem Code, verschlüsselte Nachrichten mit den Adressen |
| `scripts/net/net_board.gd` | Anschluss an den Vermittlungsdienst (zuhören, ablegen) |
| `scripts/net/net_punch.gd` | ein Verbindungsversuch: Adressen sammeln (STUN), Lochstanzen, Pakete durchreichen |
| `scripts/net/net_wire.gd` | UDP-Anschluss dafür (IPv4 und IPv6, ohne festen Port) |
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
| `scripts/net/online_session.gd` | Sitzung von Lobby bis Ende: Treffpunkt, Verbindungsversuche, Portfreigabe, Codes, Lobby-Abgleich |
| `scripts/ui/code_entry.gd` | Code-Eingabe (Controller, Maus, Tastatur, Einfügen) |
| `scripts/ui/online_banner.gd` | Tafel mit Code und Erreichbarkeit in der Lobby |

## Tests

`godot --headless --audio-driver Dummy --path . -s res://tests/net_test.gd`

`godot --headless --audio-driver Dummy --path . -s res://tests/punch_test.gd` (Lochstanzen in einem nachgebauten
Internet, `tests/sim_net.gd`: alle Paarungen von Router-Arten, gleiches WLAN, Anschluss hinter dem Netz des
Anbieters, IPv6, ohne STUN, falscher Schlüssel, späte Antwort; dazu Code und Nachrichten des Treffpunkts)

`godot --headless --audio-driver Dummy --path . -s res://tests/meet_test.gd` (Host und Gast finden sich mit dem
kurzen Code über einen nachgebauten Vermittlungsdienst und STUN-Server auf 127.0.0.1, `tests/fake_services.gd`,
und sprechen über den gestanzten Weg: Was der Dienst zu sehen bekommt, Ausfall eines Dienstes, Rundruf ohne
Internet, langer Code, falscher Code, Wiederverbinden)

`godot --headless --audio-driver Dummy --path . -s res://tests/meet_live.gd` (nur von Hand und sparsam: derselbe
Ablauf mit den echten öffentlichen Diensten, beide Seiten an diesem Rechner)

`godot --headless --audio-driver Dummy --path . res://tests/online_test.tscn` (Menü, Code-Eingabe, Lobby mit echtem Hauptprogramm)

`godot --headless --audio-driver Dummy --path . res://tests/online_game_test.tscn` (zwei Instanzen des Spiels:
Der Test startet einen zweiten Prozess als Gast; beide spielen mit Lobby und Spielbildschirm eine ganze Partie.
Der Gast tritt mit dem kurzen Code bei. Er verliert unterwegs einmal die Verbindung, der Computer vertritt ihn, er kommt von selbst zurück.
Mit Fenster und `-- --shots=ORDNER` speichert der Test Bilder beider Seiten.)

Host und Gast laufen über echte, verschlüsselte Verbindungen auf 127.0.0.1:

- Code, Verschlüsselung (Wiederholung, Veränderung, falscher Code), Nachrichtenformat
- Sicht: keine fremden Karten, kein Zufall
- Regelprüfung: nicht am Zug, zu wenig Rohstoffe, fremdes Angebot annehmen, falsch abwerfen …
- falscher Code, Sperre nach vielen Versuchen, kein Host erreichbar
- verformte Nachrichten, Nachrichtenflut, zu große Pakete: getrennt, Zustand unverändert
- **ganze Partie** über das Netz: drei Computer am Host, der Gast spielt über das Netz mit
- **Abbruch und Wiederverbinden** mitten in der Partie, Fremder ohne Kennung wird abgewiesen
