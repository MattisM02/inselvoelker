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
| 6 | Code aus 6 Zeichen, Schlüsselaustausch mit Passwort, Gastgeber bestätigt jeden Neuen (22.12.2026) | fertig |

## So läuft es für Spieler

Mattis (19.12.2026): „Baue es so, dass Spieler nichts einstellen müssen und so, dass es einfach ist.“

1. Der Gastgeber wählt „Online hosten“. Oben steht **ein** Code aus 6 Zeichen (z. B. `K7P-2QX`);
   er liegt schon in der Zwischenablage.
2. Der Freund wählt „Online beitreten“ und gibt den Code ein (oder fügt ihn ein – auch mitten aus einer
   Nachricht wie „Code: k7p-2qx“).
3. „Verbinde …“, dann „Verbunden – warte, bis der Gastgeber dich annimmt …“.
4. Beim Gastgeber erscheint unter dem Code eine Tafel „Anna möchte mitspielen“ mit **Annehmen** (A) und
   **Ablehnen** (B), auch mit der Maus. Erst nach „Annehmen“ sitzt Anna in der Lobby. Computer und
   Gäste, die nach einem Abbruch mit ihrer Kennung zurückkommen, werden nicht gefragt.

Kein Antwort-Code, kein Router, keine Adresse, kein Konto. Derselbe Code gilt im eigenen WLAN und über das Internet.

Beide Spiele gehen online: Der Gastgeber wählt vorab unter „Online hosten“ Modus (Klassisch oder **Archipel**)
und Brettgröße (#284); in der Lobby wechselt er mit ◀ ▶ nur noch zwischen Klassisch und Archipel, die Größe
wird dort angezeigt. Die Gäste sehen die Wahl sofort. Wie das Archipel über die Leitung läuft, steht im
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
2. **Adressen tauschen am Treffpunkt.** Aus den ersten drei Zeichen des Codes folgt ein zufällig aussehender
   Name. Unter diesem Namen legen beide Seiten bei einem öffentlichen Vermittlungsdienst kurze Nachrichten ab
   (`scripts/net/net_meet.gd`, `scripts/net/net_board.gd`): Der Gast ruft mit seinem Wert für den
   Schlüsselaustausch, der Host antwortet mit seinem Wert und seinen Adressen – verschlüsselt mit dem
   gemeinsamen Schlüssel, den nur bekommt, wer alle 6 Zeichen kennt. Dann schickt der Gast seine Adressen,
   ebenso verschlüsselt. Gleichzeitig ruft der Gast im eigenen Netz nach dem Host (Rundruf); dort geht es auch
   ganz ohne Internet.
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
geklappt hat, den langen Ersatzcode (15 Zeichen, mit Adresse).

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
- **Speichern:** nur der Host (wie gewohnt automatisch nach jedem Zug). Im Spielstand trägt jeder Platz eines
  Gastes `"online": true` (auch wenn gerade der Computer für ihn spielt), die Karte im Menü `meta.online`. Unter
  „Spiel laden“ geht ein Online-Spielstand an einem Gerät weiter; Plätze der Gäste werden Controllern zugeteilt.
- **Online fortsetzen** (23.12.2026, klassisch und Archipel): „Online spielen“ → „Online fortsetzen“ (nur mit
  solchen Spielständen; gibt es beides, erst „Klassisch“ oder „Archipel“, klassisch dann die Spielstände mit
  Online-Mitspielern). Der Host bekommt einen neuen Code und die Platzwahl „Wer spielt welches Volk?“ mit
  Codetafel (`main._resume_online`, `seat_assign.gd` mit `net`): Seine eigenen Plätze nimmt er wie beim Laden,
  jeder Platz eines Gastes wartet als reservierter Gast ohne Verbindung (`NetHost.reserve`). Fragt jemand mit dem
  neuen Code an, zeigt die Karte des Platzes mit gleichem Namen (sonst des ersten freien) die Anfrage; A nimmt an,
  B lehnt ab, ⯇ ⯈ wählt einen anderen freien Platz. Der Angenommene kommt wie ein Zurückkehrender mit der
  Kennung des Platzes hinein (`NetHost.answer(key, yes, gid)`). Neue ohne freien Platz sind abgewiesen. Fehlt
  jemand, lässt X den Computer übernehmen; die Partie startet, sobald alle Plätze besetzt oder übergeben sind,
  und der Computer spielt diese Plätze wie bei einem getrennten Gast (`net_away`, im Spielstand bleiben sie
  Online-Plätze). Gäste sehen bis zum Start „Angenommen – warte auf den Start …“ in der Code-Eingabe.
- **Nach dem Spiel:** „Zur Lobby“ beim Host holt alle Gäste zurück in die Lobby.
- **Zeiger des Gegners** (Mattis 22.12.2026, klassisch und Archipel, `scripts/net/net_pointer.gd`): Wählt ein
  Mensch am Zug einen Platz (Straße, Siedlung, Stadt, Sturm; im Archipel Feld, Werkstatt, Seeweg, Ausbau) oder
  fährt mit der Maus darüber, sehen alle anderen Rechner dieselbe Markierung durchsichtig in seiner Volksfarbe
  mit Namensschild; sie gleitet weich zur neuen Stelle. Über die Leitung geht nur `{"t": "ptr", "k": Art, "i":
  Stelle}` – nur bei Änderung, höchstens 10 je Sekunde. Der Host leitet nur Zeiger des Platzes am Zug weiter
  (höchstens alle 50 ms je Gast, das Neueste gewinnt). Der Zeiger verschwindet bei Abbruch der Wahl, beim
  Zugwechsel und bei Verbindungsverlust; Computer zeigen ihre Züge ohnehin.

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
- Der Gast merkt sich seine Kennung je Code 12 Stunden auf der Platte (`user://online_rejoin.json`). Schließt er
  das Spiel (oder stürzt es ab) und tritt mit demselben Code wieder bei, sitzt er sofort wieder auf seinem Platz.
- Aussetzer, bevor getrennt wird: Der Gast fragt in der Partie jede Sekunde nach (`ping`). Kommt 3 Sekunden lang
  nichts, zeigt der Gast „Verbindung hakt – warte auf den Host …“ und der Host „Verbindung zu … hakt …“, bis wieder
  etwas kommt („Verbindung wieder da.“). Direkt nach dem Anfangsstand darf ein Gast 8 Sekunden schweigen (er baut
  den Spielbildschirm).
- Kommt beim Gast 10 Sekunden lang gar nichts vom Host, trennt der Gast selbst und verbindet neu
  (`NetClient.DEAD_MS`), auch wenn ENet noch nicht getrennt hat: Nach Paketverlust wartet ENet mit jeder
  Wiederholung doppelt so lange, ohne Obergrenze; nach einem Ausfall blieb so die Richtung zum Gast bis über eine
  Minute stumm, obwohl die Leitung längst wieder ging. Der Host ersetzt die alte Verbindung beim Wiederverbinden
  (kein „Computer übernimmt“). Kommt 12 s lang gar kein Paket vom Host, trennt der Gast, der Host nach 15 s
  ohne Paket vom Gast (`NetLink.GUEST_TIMEOUT_MAX_MS`, `HOST_TIMEOUT_MAX_MS`, gemessen von der Zustellsicherung):
  Der Gast gibt zuerst auf und kommt selbst zurück.
- Archipel: Kommt die Antwort auf einen eigenen Wunsch erst nach Ablauf der Wartezeit (3 Sekunden), hat der Host
  ihn trotzdem ausgeführt; der Bildschirm des Gastes ordnet sich dann neu ein (`ANet._stale_mode`).
- Beendet der Host das Spiel, erfahren die Gäste den Grund sofort („Der Host hat das Spiel beendet.“)
  und landen in der Code-Eingabe. Fällt der Host ohne Abschied aus, endet die Partie für die Gäste nach
  den 90 Sekunden; der Host hat den Spielstand.
- Im Spielstand bleibt ein vertretener Platz ein Mensch.

### Zustellsicherung (`scripts/net/net_sicher.gd`, Version 4, 24.12.2026)

Seit Version 4 verlässt sich das Spiel nicht mehr auf die Zustellgarantie von ENet. ENet trägt die Pakete nur noch
„ohne Garantie, ohne Reihenfolge“; darüber liegt eine eigene, vom Transport unabhängige Schicht:

- Jede Nachricht (auch die Anmeldung) wird in Teile zu höchstens 1000 Bytes zerlegt, jedes Teil hat eine laufende
  Nummer. Die Gegenseite quittiert „alles bis n“ plus eine Bitmaske für die nächsten 32 Teile.
- Was 250 ms (oder die doppelte gemessene Laufzeit) ohne Quittung bleibt, geht erneut hinaus, nie seltener als
  einmal je Sekunde. Doppelte Teile verwirft der Empfänger an der Nummer; ausgeliefert wird in der Reihenfolge des
  Absenders. Die Verschlüsselung darüber (laufende Nummer im MAC) bleibt unverändert.
- Jede Sekunde geht ein Lebenszeichen hinaus. Daran misst jede Seite, wie lange nichts mehr kam; der Zeitablauf von
  ENet selbst steht auf 60 s und greift praktisch nie.
- Wer gehen muss (falscher Code, Rauswurf, andere Version), bleibt verbunden, bis die Begründung quittiert ist,
  höchstens 3 s.
- Ein Gast mit Version 3 schickt seine Anmeldung im alten Format und bekommt die Absage „verschiedene
  Spielversionen“ im alten Format; ein Gast mit Version 4 schickt sie zusätzlich im alten Format, damit ein Host mit
  Version 3 ihm dasselbe sagen kann.

Warum: ENet verdoppelt die Wartezeit mit jeder Wiederholung. Nach einem Ausfall von 10 s blieb eine Richtung lange
stumm, und ENet trennte kurz nach der Rückkehr der Leitung, weil seine eigenen Lebenszeichen zu alt waren. Dieselbe
Schicht passt später auf jeden anderen Transport (WebRTC, Relay), der nur einzelne Pakete trägt.
Die ENet-Aufrufe selbst stecken seit dem 24.12. in `scripts/net/net_pipe_enet.gd`; `net_link.gd` spricht nur noch
mit dieser Leitung (öffnen, Ereignisse, Paket senden, Ende trennen).
Eine andere Leitung hängt man mit `start_host_on(pipe, code)` / `start_client_on(pipe, ende, code)` ein. Die Anmeldung
im alten Format (Protokoll 3) schickt der Gast nur, wenn die Leitung `has_legacy()` meldet (ENet: ja); kommt sie
nach der Anmeldung noch einmal an (verdoppelndes Relay), wird sie übergangen.
`tests/net_sicher_test.gd` prüft sie ohne Netz (Verlust bis 40 %, Verdoppeln, Vertauschen, Ausfall 10 s, 300 KB,
unsinnige Pakete).

### Schlechte Leitung (`tests/net_lag_test.gd`, 23.12.2026)

Gemessen mit Verzögerung 100/300/800 ms, Verlust 5/15 % und Ausfällen von 2–10 s, klassisch und Archipel,
Ausfall während ein Wunsch des Gastes unterwegs ist und während der Host verschickt. Befunde und was geändert ist:

| Fall | vorher | jetzt |
| --- | --- | --- |
| Größe eines Schritts (klassisch) | 3,9 KB, 3–5 UDP-Teile; ein verlorener Teil hält die ganze Nachricht auf | gepackt 0,65 KB, ein Paket (`NetLink._pack`, Deflate ab 200 Bytes, Version 3) |
| Verbindungsaufbau bei 800 ms | nie (Grenze 10 s, der Aufbau braucht gut 12 s) | gut 12 s; Grenze 20 s, beim Wiederverbinden nach der gemessenen Laufzeit, mindestens 12 s |
| Verbindungsaufbau bei 300 ms | 6–10 s bei 10 s Grenze: oft knapp gescheitert | sicher innerhalb der Grenze |
| Ausfall 5–10 s | ENet trennte oft schon nach 5–8 s (Grenze 32 Wiederholungen), der Host meist zuerst: „Computer übernimmt“ | Gast gibt zuerst auf und verbindet selbst neu oder die Leitung erholt sich; zurück bei 100 ms nach 3–12 s |
| Nach Ausfall bei 15 % Verlust | Richtung zum Gast minutenlang stumm, ohne Trennung (Partie stand) | nach 10 s Stille verbindet der Gast neu; zurück nach 20–40 s |
| ENet-Drossel | nach Laufzeitsprüngen ein Paket je Laufzeit | Drossel wird nie langsamer (`THROTTLE_DECEL`) |
| Ausfall 10 s (seit Version 4, Zustellsicherung) | ENet trennte kurz nach der Rückkehr der Leitung, danach 20–40 s Neuaufbau; `net_lag_test` scheiterte daran lokal in 3 von 5 Läufen | Leitung läuft gut 1 s nach der Rückkehr weiter, ohne Neuverbinden; `net_lag_test` dreimal hintereinander grün |
| doppelte Antworten, Lücken, Spiegel ≠ Host | – | in keinem Fall |

Grenzen: Archipel-Stände sind schon im Regelkern gepackt (Base64) und bleiben 1,6 KB (zwei Teile). Bei 800 ms und
15 % Verlust ist das Spiel zäh (Antwort im Mittel 3–5 s) und die Verbindung reißt gelegentlich, kommt aber zurück.
Scheitert der DTLS-Handschlag am Verlust, wird er nie fertig (Godot); erst der nächste Versuch nach Ablauf der
Grenze hilft.

## Offene Punkte

- Archipel online: Der Host speichert auf einem eigenen Platz (`partie_online.json`), der Spielstand vom Tisch bleibt unberührt. Fortsetzen über „Online-Archipel fortsetzen“ in der Moduswahl, an einem Gerät; Gäste speichern nicht.
- Online fortsetzen: Wer fehlt, kann erst wieder dazu, wenn die Partie neu fortgesetzt wird (mitten in der Partie
  kommt niemand Neues hinein, auch nicht auf einen vom Computer übernommenen Platz). Archipel-Spielstände von vor
  dem 23.12.2026 kennen die Online-Plätze nicht und gehen nur an einem Gerät weiter.
- Ein Rechner eines Gastes stellt einen Spieler.
- Über das Internet ist nur der Ablauf mit nachgebauten Routern getestet und ein Echtlauf mit den
  öffentlichen Diensten an **einem** Anschluss; ein Test zwischen zwei verschiedenen Anschlüssen steht aus.
- Es gibt keinen Server, der Daten weiterleitet: Bei den oben genannten strengen Anschlüssen klappt es nicht.
- Der Treffpunkt hängt an einem fremden, kostenlosen Dienst (siehe Empfehlung oben).
- Der äußere DTLS-Schlüssel ist fest im Spiel; die Echtheit kommt aus dem Schlüsselaustausch mit dem Code (siehe Sicherheit).
- Die Kurvenrechnung des Schlüsselaustauschs (X25519) ist in GDScript nachgebaut, weil Godot sie nicht anbietet;
  sie ist gegen den Testvektor aus RFC 7748 geprüft, aber nicht unabhängig begutachtet.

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
  jede Aktion geht als Wunsch an den Host, ohne dass der Gast blockierend wartet (`call_async`; der Bildschirm
  bleibt flüssig). Bis die Antwort da ist, ruht die Bedienung (Zoom und Pause gehen), nach 150 ms steht
  „Wartet auf den Host“ in den Tastenhinweisen; beim Würfeln schütteln die Würfel sofort in der Hand und fliegen
  mit den Augen des Hosts. Herstellen, Rückgängig und Tausch mit der Bank rechnet der Spiegel sofort selbst vor
  (`NetArchipel.PREDICT`, reine Lagerrechnung ohne Zufall und Nebel); lehnt der Host ab, gilt wieder sein letzter
  Stand, und der vorhergesagte Beleg wird durch den des Hosts ersetzt. So läuft der ganze Archipel-Bildschirm
  (Werkbank, Seewege, Sturm, „Seit deinem Zug“, Siegtafel, Spielgeschwindigkeit) unverändert auch beim Gast.
  Gemessen im Stresstest (`-- --archipel`, 25–70 ms Verzögerung mit Schwankung und Verlust): längste Eingabe bis
  zur Rückmeldung 8 ms (vorher bis 3054 ms), bei Antwortzeiten des Hosts von im Schnitt 0,2–0,6 s.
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

Mattis (22.12.2026): „Mache den Online-Code viel kürzer.“

**Der Code:** 6 Zeichen in zwei Dreiergruppen, z. B. `K7P-2QX`. Zeichen: Ziffern 2–9 und Großbuchstaben ohne
I, L, O und U – nichts, was man verwechselt (0/O, 1/I/L, U/V). Das sind 30 Tasten; am Controller wählt man
sie mit dem Steuerkreuz. Kleinbuchstaben, Leerzeichen und Bindestriche sind beim Eintippen egal. Einfügen geht
auch aus einer ganzen Nachricht („Hier der Code: k7p-2qx“).

- Die **ersten drei Zeichen** nennen den Treffpunkt beim Vermittlungsdienst. Das ist bewusst kein Geheimnis
  (es gibt nur 24.389 Treffpunkte); es trennt nur die Spiele voneinander.
- **Alle sechs Zeichen** sind das Passwort für den Schlüsselaustausch (siehe unten). Wer nicht alle sechs hat,
  kann nichts lesen und kommt nicht hinein.
- Keine Prüfziffer: Ein Tippfehler zeigt sich nach rund zehn Sekunden als „Der Code stimmt nicht oder das
  Spiel ist nicht mehr offen.“ – dieselbe Meldung wie bei einem Code, unter dem kein Spiel offen ist.

**Gültigkeit:** Jede Lobby bekommt einen neuen Code. Er gilt, solange die Lobby offen ist; während der Partie
nur noch zum Wiederverbinden (mit der geheimen Kennung des Gastes). Neue Mitspieler kommen während der Partie
nicht hinein. Schließt der Host die Lobby, gilt der Code nicht mehr.

**Der lange Ersatzcode** (15 Zeichen: die 6 Zeichen plus 9 Zeichen mit Adresse und Port des Hosts) gilt
weiter und wird bei der Eingabe an der Länge erkannt. Die Tafel zeigt ihn nur, wenn der Treffpunkt ausfällt und
der Port des Hosts offen ist.

## Sicherheit im Einzelnen

Warum 6 Zeichen reichen: Früher war der Code selbst der Schlüssel; dann muss er lang sein, sonst probiert ein
Mithörer in Ruhe alle Codes durch. Jetzt trägt ein **Schlüsselaustausch mit Passwort** die Sicherheit, und den
Rest erledigt der Gastgeber, der jeden Neuen sieht und bestätigt.

1. **Schlüsselaustausch mit Passwort** (`scripts/net/net_pake.gd`, Verfahren CPace mit X25519, wie in
   draft-irtf-cfrg-cpace): Aus Code und einer frischen Sitzungskennung wird ein Punkt auf der Kurve. Beide
   Seiten schicken je einen Wert und kommen nur dann auf denselben Schlüssel, wenn sie denselben Code haben.
   - Ein **Mithörer** (am Vermittlungsdienst, im WLAN, unterwegs im Internet) sieht nur Kurvenpunkte. Aus
     ihnen kann er den Code **nicht** in Ruhe ausrechnen, auch nicht durch Ausprobieren aller 729 Millionen
     Codes.
   - Wer **raten** will, muss selbst mitreden: Jeder Versuch ist genau ein Tipp und kostet einen Ruf beim Host.
   - Der Austausch läuft zweimal: am Treffpunkt (schützt die Adressen) und beim Verbinden (schützt die Partie).
     Jedes Mal mit frischem Zufall: Eine aufgezeichnete Sitzung hilft für die nächste nicht.
   - In GDScript dauert ein Austausch rund 100 ms je Seite (gemessen: 39 ms je Kurvenrechnung).
2. **Der Gastgeber bestätigt jeden Neuen.** „Anna möchte mitspielen – Annehmen / Ablehnen“. Selbst wer den Code
   errät (oder irgendwo mitliest, wo der Code weitergegeben wurde), sitzt erst nach „Annehmen“ in der Lobby.
   Abgelehnt heißt: Verbindung zu, Meldung „Der Gastgeber hat abgelehnt.“ Höchstens drei Anfragen warten
   gleichzeitig. Ohne Nachfrage kommen nur Gäste zurück, die der Gastgeber in dieser Lobby schon angenommen hat
   (mit ihrer geheimen Kennung).
3. **Ratebremse:**
   - Am Treffpunkt beantwortet der Host höchstens 20 neue Rufe je Minute.
   - Beim Verbinden: Nach 5 falschen Codes von einer Adresse nimmt der Host von dort 60 s nichts mehr an, nach
     10 falschen Codes insgesamt (gleich von wo) ebenfalls 60 s lang niemanden.
   - Der Vermittlungsdienst selbst lässt je Anschluss 250 Nachrichten am Tag zu.
   Wer nur den Treffpunkt kennt, muss unter 24.389 Möglichkeiten raten; bei 20 Versuchen je Minute sind das im
   Schnitt rund 10 Stunden – und danach fragt der Gastgeber trotzdem, ob er mitspielen darf.
4. **Zwei Schichten Verschlüsselung** auf der Verbindung:
   - Außen DTLS (verschlüsseltes UDP) mit wechselnden Sitzungsschlüsseln.
   - Innen eine eigene Sitzung mit dem Schlüssel aus dem Austausch (`scripts/net/net_crypto.gd`): AES-256,
     HMAC-SHA-256, je Verbindung und Richtung eigene Schlüssel, laufende Nummer gegen Wiederholen und Vertauschen.
   - Ehrlich gesagt: Das DTLS-Zertifikat ist für alle Spieler gleich und liegt offen im Code
     (`scripts/net/net_transport.gd`), weil Godot ein frisch erzeugtes Zertifikat beim Gast nicht annimmt.
     DTLS allein beweist also nicht, wer der Host ist; das beweist der Schlüsselaustausch.
5. **Keine Objekte, kein Code über das Netz.** Nachrichten sind schlichtes JSON aus Zahlen, Text, Listen und
   Wörterbüchern. Kein `bytes_to_var`, kein `str_to_var`. Tiefe und Größe sind begrenzt.
6. **Größenlimit:** Gast → Host höchstens 2 KB je Nachricht, Host → Gast höchstens 512 KB. Gepackte Nachrichten
   werden in Schritten entpackt und bei Überschreiten der Grenze abgebrochen (keine Packbombe). Gast-Nachrichten
   müssen gültiges UTF-8 ohne Nullzeichen sein.
7. **Ratenlimit:** je Gast 60 Nachrichten auf einmal, dauerhaft 30 je Sekunde; wer mehr schickt, wird getrennt.
   Höchstens 16 offene Wünsche je Gast. Anmeldungen (jede kostet den Host ~0,1 s Rechenzeit für den
   Schlüsselaustausch): je Adresse 12 auf einmal, dann eine je 2 s, alle zusammen 24 auf einmal, dann eine je
   Sekunde; darüber antwortet der Host „gerade keine Anmeldung“, ohne zu rechnen.
   Namen verlieren Steuer- und unsichtbare Zeichen (Zeilenumbrüche werden zu Leerzeichen).
8. **Strenge Formprüfung** jeder Gast-Nachricht (`scripts/net/net_proto.gd`) und jeder Nachricht am Treffpunkt
   (`NetMeet.form_ok`): nur bekannte Arten und Felder, jedes mit Typ und Bereich.
9. **Zeitlimits:** 10 s für den Verbindungsaufbau, 8 s für die Anmeldung; ein Wunsch wartet höchstens 20 s.
10. **Lochstanzen** (`net_punch.gd`): Jedes Paket trägt eine Signatur mit dem Schlüssel aus dem Austausch am
    Treffpunkt. Ohne ihn antwortet das Spiel auf nichts und reicht nur Pakete der Gegenstelle weiter, mit der
    das Lochstanzen geklappt hat.
11. **Wiederverbinden:** Jeder Gast bekommt beim Beitritt eine geheime Kennung. Reißt die Verbindung ab, bleibt
    sein Platz reserviert; nur mit Code **und** Kennung kommt er auf seinen Platz zurück.
12. **Auch der Gast prüft:** Passt eine Nachricht des Hosts nicht zur Partie (oder lässt sie sich nicht öffnen,
    weil am anderen Ende jemand ohne den Code sitzt), trennt der Gast.

**Was bleibt (ehrliche Einschätzung):**

- Wer den Code kennt, weil er ihn gesehen hat (Bildschirm im Stream, weitergeleitete Nachricht), kann eine
  Anfrage stellen. Er kommt nur hinein, wenn der Gastgeber auf „Annehmen“ drückt. Darum steht in der Tafel
  „Nimm nur an, wen du kennst.“ Der Name in der Anfrage ist frei gewählt und beweist nichts.
- Wer den Code kennt **und** die Leitung zwischen beiden umleiten kann, könnte sich dazwischenschalten. Das ist
  derselbe Fall wie bei jedem Passwort, das man weitergibt.
- Wer den Vermittlungsdienst betreibt oder im selben WLAN mithört, sieht, **dass** gerade jemand an einem der
  24.389 Treffpunkte ein Spiel sucht, und kennt damit die ersten drei Zeichen. Adressen, Namen und Spiel sieht
  er nicht. Die Internetadresse der Spieler sieht der Dienst wie jede Webseite.
- Die Kurvenrechnung ist selbst geschrieben (Godot hat keine); geprüft gegen den Testvektor aus RFC 7748 und
  mit Tests (gleicher Code → gleicher Schlüssel, ein Zeichen anders → anderer Schlüssel), aber nicht von
  Fachleuten begutachtet.
- Zum Vergleich der alte Code aus 16 Zeichen: Er war ohne Bestätigung durch den Gastgeber, aber mit 64 Bit
  Geheimnis praktisch nicht zu raten. Der neue ist kürzer, beim Raten am Gesprächspartner gebremst und hat den
  Gastgeber als letzte Tür. Gegen Mithörer ist er mindestens so gut wie vorher: Ein Mitschnitt verrät den Code
  nicht, und wer den Code später erfährt, kann alte Mitschnitte trotzdem nicht lesen (früher hätte er es gekonnt).
- Ein Störer, der den Host erreicht, kann mit vielen Fehlversuchen das Beitreten jeweils eine Minute lang
  blockieren. Hinein kommt er dadurch nicht.

Im Vergleich zu Steam Remote Play Together: Dort wird das Bild des Hosts gestreamt, jeder Mitspieler sieht
denselben Bildschirm (also auch fremde Karten bei „Rohstoffe verdeckt“) und steuert den Rechner des Hosts
mit. Hier hat jeder sein eigenes scharfes Bild, eigene Karten, und kann nur gültige Spielzüge schicken.

## Aufbau im Code

| Datei | Aufgabe |
| --- | --- |
| `scripts/net/net_code.gd` | Einladungscode (6 Zeichen; langer Ersatzcode) bauen, lesen, in Text finden |
| `scripts/net/net_pake.gd` | Schlüsselaustausch mit dem Code als Passwort (CPace, X25519 in GDScript) |
| `scripts/net/net_meet.gd` | Treffpunkt: Name aus den ersten drei Zeichen, Nachrichten mit Austausch und verschlüsselten Adressen |
| `scripts/net/net_board.gd` | Anschluss an den Vermittlungsdienst (zuhören, ablegen) |
| `scripts/net/net_punch.gd` | ein Verbindungsversuch: Adressen sammeln (STUN), Lochstanzen, Pakete durchreichen |
| `scripts/net/net_wire.gd` | UDP-Anschluss dafür (IPv4 und IPv6, ohne festen Port) |
| `scripts/net/net_crypto.gd` | Verschlüsseln und Signieren mit dem Schlüssel aus dem Austausch |
| `scripts/net/net_proto.gd` | Nachrichtenformat, Grenzen, Formprüfung |
| `scripts/net/net_transport.gd` | festes DTLS-Schlüsselpaar (siehe oben) |
| `scripts/net/net_pipe_enet.gd` | die Leitung: alles ENet-eigene (öffnen, Ereignisse, Pakete ohne Garantie, trennen, schließen); eine andere Leitung (WebRTC, Relay) bietet dieselbe Schnittstelle |
| `scripts/net/net_sicher.gd` | Zustellsicherung über der Leitung (Nummern, Quittungen, Wiederholungen, Lebenszeichen) |
| `scripts/net/net_link.gd` | Verbindung, Anmeldung, Limits, Sperre; kennt den Transport nur über die Leitung |
| `scripts/net/net_view.gd` | Sicht eines Platzes (was verschickt werden darf) |
| `scripts/net/net_rules.gd` | Wunsch prüfen und auf die echte Partie anwenden |
| `scripts/net/net_host.gd` | Host: Gäste, Plätze, Ereignisse verteilen, Wiederverbinden |
| `scripts/net/net_pointer.gd` | Zeiger des Spielers am Zug auf allen Rechnern (senden gedrosselt, weiterleiten, aufräumen) |
| `scripts/game/recap.gd` | Merkliste „Seit deinem Zug“ je Platz; der Host schickt sie beim Wiederverbinden mit (nur dem eigenen Platz, gefiltert mit `net_view.gd`) |
| `scripts/net/net_game.gd` | Partie beim Gast: Spiegel, jede Aktion wird zum Wunsch |
| `scripts/net/net_client.gd` | Gast: verbinden, Spiegel aktuell halten |
| `scripts/net/net_aufbau.gd` | Aufbau (dritter Modus): Mitschrift des Hosts statt einzelner Sichten, Abbild beim Gast (`scripts/aufbau/b_replica.gd`); siehe `docs/aufbau.md` |
| `scripts/net/online_session.gd` | Sitzung von Lobby bis Ende: Treffpunkt, Verbindungsversuche, Portfreigabe, Codes, Lobby-Abgleich |
| `scripts/ui/code_entry.gd` | Code-Eingabe (Controller, Maus, Tastatur, Einfügen) |
| `scripts/ui/online_banner.gd` | Tafel mit Code und Erreichbarkeit in der Lobby |

## Tests

`godot --headless --audio-driver Dummy --path . -s res://tests/net_test.gd`

`godot --headless --audio-driver Dummy --path . -s res://tests/net_fuzz_test.gd` (unter 2 Minuten: ein Test-Gast
schickt dem eigenen Host zufällige, zu große, abgeschnittene und falsch gepackte Nachrichten, alte Versionen,
Wünsche außerhalb seines Zugs, Fluten von Nachrichten und Anmeldungen; Host bleibt stabil, Zustand gültig,
Speicher wächst nicht. Engine-Meldungen bei abgebrochenen DTLS-Handschlägen und bei kaputtem Packinhalt hinter
gültigem Kopf lassen sich aus dem Spiel nicht unterdrücken: höchstens eine Zeile je Verbindung, die dabei getrennt wird.)

`godot --headless --audio-driver Dummy --path . -s res://tests/punch_test.gd` (Lochstanzen in einem nachgebauten
Internet, `tests/sim_net.gd`: alle Paarungen von Router-Arten, gleiches WLAN, Anschluss hinter dem Netz des
Anbieters, IPv6, ohne STUN, falscher Schlüssel, späte Antwort; dazu Code und Nachrichten des Treffpunkts)

`godot --headless --audio-driver Dummy --path . -s res://tests/meet_test.gd` (Host und Gast finden sich mit dem
kurzen Code über einen nachgebauten Vermittlungsdienst und STUN-Server auf 127.0.0.1, `tests/fake_services.gd`,
und sprechen über den gestanzten Weg: Was der Dienst zu sehen bekommt, Ausfall eines Dienstes, Rundruf ohne
Internet, langer Code, falscher Code – auch am selben Treffpunkt –, Wiederverbinden)

`godot --headless --audio-driver Dummy --path . -s res://tests/meet_live.gd` (nur von Hand und sparsam: derselbe
Ablauf mit den echten öffentlichen Diensten, beide Seiten an diesem Rechner)

`godot --headless --audio-driver Dummy --path . res://tests/online_test.tscn` (Menü, Code-Eingabe, Lobby mit echtem Hauptprogramm)

`godot --headless --audio-driver Dummy --path . res://tests/online_game_test.tscn` (zwei Instanzen des Spiels:
Der Test startet einen zweiten Prozess als Gast; beide spielen mit Lobby und Spielbildschirm eine ganze Partie.
Der Gast tritt mit dem kurzen Code bei. Er verliert unterwegs einmal die Verbindung, der Computer vertritt ihn, er kommt von selbst zurück.
Ab Zug 12 speichert der Host in seinem Zug, beendet die Sitzung und setzt den Spielstand unter „Online fortsetzen“
mit neuem Code fort; der Gast tritt damit bei, der Host nimmt ihn an, er sitzt auf seinem alten Platz, und die Partie
geht bis zum Sieg weiter. `tests/archipel_online_test.tscn` prüft dasselbe im Archipel.
Mit Fenster und `-- --shots=ORDNER` speichert der Test Bilder beider Seiten.)

`godot --headless --audio-driver Dummy --path . -s res://tests/net_lag_test.gd` (unter einer Minute: Host und Gast
im selben Prozess über den Störer `tests/lossy_link.gd`, sieben Leitungen von 100 ms/5 % bis 800 ms/15 % mit Ausfällen
von 2–10 s, klassisch und Archipel, jeder Fall in einem eigenen Prozess, alle zugleich. Geprüft: nichts hängt, jeder
Wunsch genau einmal beantwortet, Schritte des Hosts lückenlos und in Reihenfolge, Spiegel = Host bei jeder
Entscheidung und am Ende, beide Seiten zeigen den Ausfall, danach geht es von selbst weiter. Tabelle mit Antwortzeit,
Trennungen, Rückkehr und Nachrichtengröße; einzeln `-- --case=N`, mit Ablauf `-- --log`.)

`godot --headless --audio-driver Dummy --path . -s res://tests/online_multi_test.gd [-- --quick]` (echte Partien in
mehreren Prozessen ohne Bildschirm, 23.12.2026: je Fall ein Host-Prozess und 1–3 Gast-Prozesse über echte, verschlüsselte
Verbindungen, teils über den Störer `tests/lossy_link.gd`. Computer spielen alle Plätze bis zum Sieg, klassisch und Archipel;
die Plätze der Gäste spielt jeweils ihr eigener Prozess über den Spiegel. Nach jedem Schritt des Hosts hält jeder Prozess eine
Prüfsumme des öffentlichen Stands fest, je Feld; am Ende vergleicht der Host alle – ein Desync nennt Schritt, Zug und die
abweichenden Felder. Störungen: Leitung kurz weg, viel Verlust, Gast geht und kommt zurück, Gast schließt das Spiel und
tritt mit seiner Kennung neu bei (neuer Prozess), Host ohne Fokus, Online fortsetzen mit neuem Code, ein Gast fehlt und der
Computer übernimmt (der Fehlende wird danach abgewiesen), Wünsche außer der Reihe (jeder genau einmal beantwortet),
Abwerfen alle zugleich, Handel über das Netz (klassisch und Handelstisch in beide Richtungen), Klau-Minispiel bei verdeckten
Rohstoffen (der Gast zieht selbst; keine fremden Karten, kein Zufall, kein fremder Diebstahl in seinen Nachrichten).
Ganze Reihe 6 Fälle, je zwei zugleich, etwa 3,5 Minuten; `--quick` 2 Fälle, etwa 35 Sekunden; einzeln `-- --case=N`, mit
Ablauf `-- --log`.)

`godot --headless --audio-driver Dummy --path . res://tests/online_stress_test.tscn [-- --archipel]` (lang, von
Hand: Host und zwei Gäste als echte Instanzen, jeder Gast über einen Störer `tests/lossy_link.gd` mit
Verzögerung, Schwankung und Paketverlust; unterwegs ein kurzer und ein langer Ausfall, ein Gast geht und kommt
wieder, eine Zeit hoher Verlust, ein Gast schließt das Spiel und tritt mit demselben Code neu bei, das Host-Fenster
verliert den Fokus und läuft gedrosselt. Ganze Partie bis zum Sieg; jeder Stand, den der Host einem Gast schickt,
muss dort mit gleicher Prüfsumme und in Reihenfolge ankommen, und der Spiegel des Gastes muss ihm gleichen.)

Host und Gast laufen über echte, verschlüsselte Verbindungen auf 127.0.0.1:

- Code (6 Zeichen, keine verwechselbaren Zeichen, langer Ersatzcode, Code in einer Nachricht finden),
  Schlüsselaustausch (Testvektor RFC 7748, gleicher/anderer Code), Verschlüsselung (Wiederholung, Veränderung,
  falscher Schlüssel), Nachrichtenformat
- Bestätigung durch den Gastgeber: abgelehnt, angenommen, zurück mit Kennung ohne Nachfrage, keine Anfrage
  während der Partie (`net_test.gd`, `test_ask`); in der echten Lobby mit A, B und der Maus (`online_test.tscn`)
- Sicht: keine fremden Karten, kein Zufall
- Regelprüfung: nicht am Zug, zu wenig Rohstoffe, fremdes Angebot annehmen, falsch abwerfen …
- falscher Code, Sperre nach vielen Versuchen, kein Host erreichbar
- verformte Nachrichten, Nachrichtenflut, zu große Pakete: getrennt, Zustand unverändert
- **ganze Partie** über das Netz: drei Computer am Host, der Gast spielt über das Netz mit
- **Abbruch und Wiederverbinden** mitten in der Partie, Fremder ohne Kennung wird abgewiesen
- in `online_game_test.tscn` und `archipel_online_test.tscn` vor dem echten Gast: ein falscher Code am selben
  Treffpunkt (niemand wird gefragt, Meldung beim Fremden) und ein Fremder mit dem richtigen Code, den der
  Gastgeber mit B ablehnt; der echte Gast wird mit A angenommen
