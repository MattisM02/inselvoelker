# Online im Browser: Machbarkeit und lokaler Prototyp

Stand 24.12.2026, Godot 4.8 Web-Export (Emscripten, Einzel-Thread, ohne GDExtension), Netzcode-Stand `0bf7b7e`.
Auftrag (Mattis 24.12.2026): „Ich will das Spiel über Web mit anderen spielen können, auch über Touch. Volle
Kompatibilität.“ Gemeint: Browser ↔ Browser und Browser ↔ exe in einer Partie, Host darf beides sein.

**Kurzfassung:** Es geht. Der Kern des Netzcodes (CPace-Schlüsselaustausch, net_crypto, Protokoll v3, Host prüft
alles) läuft im Browser unverändert und ist im Prototyp über WebRTC und über ein WebSocket-Relay gemessen, in allen
Paarungen (Browser↔Browser, exe↔Browser in beide Richtungen, exe↔exe). Was **nicht** geht: die heutige Schicht
darunter (UDP, ENet+DTLS, Lochstanzen, Rundruf, UPnP, Threads). Und der heutige Treffpunkt **ntfy.sh lässt aus dem
Browser kein Senden zu** (gemessen: 403 „blocked“). Ohne eigenen kleinen Dienst für die Signalisierung geht es
deshalb nicht. Empfehlung: Variante C (WebRTC direkt, Relay als Rückfall) über **einen** kleinen Dienst auf
Cloudflare (Gratisstufe, Konto nötig), Entscheidung bei Mattis.

Prototyp und Belege: `tools/web_touch/netz/` (Protokolle in `logs/`, Adressen geschwärzt).

## 1. Ist-Aufnahme: Schichten des Netzcodes im Browser

Geprüft mit einem eigenen Mini-Projekt im Web-Export (`proto/main.gd`, Probe), Belege `logs/probe_web.txt` und
`logs/probe_desktop.txt`.

| Schicht (Datei) | Was sie tut | Im Browser? | Ersatz |
| --- | --- | --- | --- |
| Treffpunkt ntfy.sh (`net_board.gd`, HTTPClient) | Zuhören (GET-Strom) und Ablegen (POST) | **Zuhören ja** (online nach 0,3 s), **Senden nein**: ntfy.sh antwortet jedem POST mit fremder Herkunft `403 {"error":"blocked","origin":"ntlb"}`, ohne Origin (exe) `200` | eigener Signalisierungsdienst (WebSocket) |
| STUN (`net_punch.gd`, PacketPeerUDP) | eigene Adresse erfahren | nein (kein UDP) | macht der Browser selbst in WebRTC: Godot-Web lieferte `srflx` nach 55 ms über stun.cloudflare.com |
| Lochstanzen + Durchreichen (`net_punch.gd`, `net_wire.gd`) | UDP-Löcher stanzen, Pakete an ENet auf 127.0.0.1 reichen | nein | ICE in WebRTC (dasselbe Prinzip, im Browser eingebaut) |
| Rundruf im eigenen Netz (`online_session.gd`, UDP 24670+) | Host im WLAN finden | nein | entfällt; ICE nimmt im selben WLAN die Hausadresse |
| UPnP (`online_session.gd`) | Portfreigabe | nein (`UPNP` nicht anlegbar) | entfällt |
| ENet + DTLS (`net_link.gd`, `net_transport.gd`) | zuverlässige, verschlüsselte Leitung | **nein**: Klasse da, aber `PacketPeerUDP.bind` → „Can't create“, `TCPServer.listen` → „Can't create“ | WebRTC-Datenkanal (DTLS ist dort eingebaut) oder WebSocket (wss) |
| PAKE (`net_pake.gd`, X25519 in GDScript) | Schlüssel aus dem Code | **ja, unverändert**: RFC-7748-Testvektor stimmt; 101 ms je Kurvenrechnung (Desktop 60 ms), ganzer Austausch beider Seiten 462 ms (Desktop 220 ms) | – |
| Sitzung (`net_crypto.gd`) | AES-256-CBC + HMAC-SHA-256, Zähler je Richtung | **ja, unverändert** (AESContext, HashingContext, Crypto.hmac_digest, constant_time_compare) | – |
| Protokoll (`net_proto.gd`, `NetLink._pack`) | JSON, Version 3, Deflate ab 200 B, Grenzen | **ja** (Deflate/StreamPeerGZIP vorhanden) | – |
| Host/Gast/Spiegel (`net_host`, `net_client`, `net_game`, `net_view`, `net_rules`, `net_archipel`) | Spiellogik über der Leitung | ja (reines GDScript, kein Netz-API) | – |
| Hintergrund-Fäden (`online_session.gd`: `_prepare_host`, `_resolve_stun`, `_upnp_remove`) | STUN/UPnP ohne Ruckeln | **nein**: `Thread.start` meldet OK, läuft aber nie (`is_started=false`, nach 500 ms nicht gelaufen). Der Gast bliebe mit kurzem Code für immer in `"resolve"` hängen | im Web gar nicht starten (WebRTC fragt STUN selbst, asynchron) |
| WorkerThreadPool (Computergegner, Archipel-Flotte) | | läuft (Aufgabe sofort erledigt, im Hauptfaden) | kein Netzthema |
| Wiederverbinden-Kennung (`user://online_rejoin.json`) | | ja (`user://` liegt im Browser in IndexedDB) | – |

**Welche Klassen fehlen im Web-Export wirklich?** Keine. Alle geprüften Klassen existieren
(`ClassDB.class_exists` für ENetConnection, PacketPeerUDP, PacketPeerDTLS, UDPServer, TCPServer, StreamPeerTCP,
HTTPClient, HTTPRequest, WebSocketPeer, WebRTCPeerConnection, WebRTCDataChannel, Crypto, AESContext,
HashingContext, HMACContext, Thread …), nur `UPNP` lässt sich nicht anlegen und `IP.get_local_addresses()` ist leer.
Die Netzklassen sind Hüllen: Sie scheitern erst beim Benutzen (Socket anlegen). **Alle zehn Skripte der Netzschicht
laden im Web** (`net_link`, `net_wire`, `net_punch`, `net_board` …), das Spiel stürzt also nicht schon beim Laden ab.
Heute würde `NetLink.start_host` im Browser an der Portprobe scheitern („kein Port frei“), der Gast hinge in `resolve`.

Desktop ohne Erweiterung: `WebRTCPeerConnection.initialize` meldet **OK**, schreibt aber „required virtual not
implemented“ – eine leere Hülle. Die exe kann WebRTC nur mit webrtc-native (siehe 2A).

## 2. Varianten

| | A) WebRTC für alles mit Browser | B) WebSocket-Relay für alle | C) WebRTC direkt, Relay als Rückfall | D) exe als WebSocket-Server |
| --- | --- | --- | --- | --- |
| Aufwand | mittel: Transport-Schicht + webrtc-native in der exe + Signalisierung (≈ 6–8 Tage) | klein bis mittel (≈ 4–5 Tage), kein WebRTC | A + Relay-Weg (≈ 8–10 Tage) | – |
| Externe Dienste | Signalisierung (eigener Dienst nötig, s. u.), STUN (Cloudflare frei), optional TURN | ein Relay-Dienst, der **jedes** Paket trägt | Signalisierung + Relay im selben kleinen Dienst | keiner, aber unbrauchbar |
| Kosten | 0 € in der Gratisstufe | 0 € solange unter den Gratisgrenzen; trägt den ganzen Spielverkehr | 0 € in der Gratisstufe; Relay trägt nur die Fälle, in denen direkt nicht geht | – |
| Datenschutz/IP | Dienst sieht IP beider Seiten beim Aufbau; die Spieler sehen gegenseitig ihre IP (wie heute) | Dienst sieht IP aller und jedes (verschlüsselte) Paket; Spieler sehen sich nicht | wie A, im Rückfall wie B | – |
| Erfolg Mobilfunk/CGNAT | wie heute exe↔exe ohne TURN: übliche Heimrouter ja, „streng ↔ üblich“ und „streng ↔ streng“ nein (Größenordnung 10–20 % der Paare, v. a. Mobilfunk) | praktisch 100 % (nur ausgehendes wss über 443) | praktisch 100 % | – |
| Latenz | direkt; lokal gemessen 6–12 ms (s. Prototyp) | über den Dienst: + Weg zum nächsten Rechenzentrum | direkt, im Rückfall wie B | – |
| Risiko exe↔exe | **keins**, wenn ENet für exe↔exe bleibt und WebRTC nur bei Browser-Beteiligung | keins, wenn ENet bleibt; sonst würde auch exe↔exe vom Dienst abhängig | keins | – |
| Spieler stellen nichts ein | ja | ja | ja | **nein** |

**A, webrtc-native für die exe:** Release `1.2.2-stable` (30.09.2026), laut Notiz „für Godot 4.3+, sollte mit allen
Godot-4-Versionen ab 4.3 laufen“; im Prototyp mit Godot 4.8 geladen und gemessen (exe↔Browser und exe↔exe). MIT,
darin libdatachannel und libjuice unter **MPL-2.0** (unverändert mitliefern ist erlaubt; Lizenztext beilegen und
auf die Quelle verweisen), usrsctp/libsrtp BSD, mbedTLS Apache-2.0. Größe: Windows x86_64 **4,1 MB** je DLL, Linux
4,3 MB, macOS 5,2 MB (Paket mit allen Plattformen 37 MB). Die `.gdextension` schließt `web` selbst aus, der
Web-Export bleibt sauber. **Kein Build für die Nintendo Switch** – für den geplanten Switch-Port bliebe dort nur
ENet (heute) oder der Relay-Weg über WebSocket.

**Signalisierung über die heute genutzten Dienste?** Nein. ntfy.sh liefert dem Browser zwar den Strom (CORS ok,
auch über `wss://ntfy.sh/<thema>/ws`), blockiert aber **jedes** Senden von einer fremden Webseite – mit den
Kopfzeilen des Spiels (`X-Cache`, `X-Firebase`) und auch ohne (gemessen mit Origin `http://127.0.0.1:8378` und
`https://example.org`: 403; ohne Origin: 200). Das ist eine Regel des Betreibers, keine CORS-Panne. STUN geht, macht
aber der Browser selbst. Es braucht also einen eigenen kleinen Dienst – oder einen selbst betriebenen ntfy-Server.

**TURN** ist nur nötig, wenn A ohne Relay auch die strengen Anschlüsse schaffen soll. Cloudflare Realtime TURN:
erste 1.000 GB im Monat frei, danach 0,05 $/GB; Zugangsdaten sind kurzlebig und müssen von einem eigenen Dienst
ausgestellt werden (Konto + API-Schlüssel). Für ein Brettspiel mit 1–3 KB je Schritt reicht das Freivolumen weit.

**D) exe als WebSocket-Server:** scheitert dreifach. Eine https-Seite darf nur `wss://` öffnen; dafür bräuchte jede
exe ein gültiges Zertifikat für eine Domain, die auf ihre Adresse zeigt (unmöglich für Heimrechner). Der Browser
müsste die exe von außen erreichen: Portfreigabe am Router (genau das, was Mattis ausgeschlossen hat), hinter
CGNAT gar nicht. Und ein Browser-Host ginge damit sowieso nicht (Browser können nicht lauschen).

**Empfehlung: C**, gemessen an „Spieler müssen nichts einstellen“ und „kein kostenpflichtiger Server“:
- exe↔exe bleibt genau wie heute (ENet+DTLS, ntfy.sh, Lochstanzen) – null Risiko für das, was läuft.
- Sobald ein Browser dabei ist: WebRTC-Datenkanal direkt (DTLS im Datenkanal, darin unverändert CPace + net_crypto).
- Klappt WebRTC nicht in 8–10 s: derselbe WebSocket zum Dienst wird zum Relay. Der Dienst sieht nur Geheimtext,
  weil die Sitzung aus dem Code darüber liegt. Kein TURN nötig (das Relay ersetzt es), also auch keine
  TURN-Zugangsdaten.
- Ein einziger kleiner Dienst für Signalisierung und Relay, z. B. ein Cloudflare Worker mit Durable Object
  (Gratisstufe: 100.000 Anfragen am Tag, WebSocket-Nachrichten zählen mit; eine Partie mit ~2.000 Nachrichten über
  das Relay wäre also ~50 Partien am Tag im Rückfall – direkt verbundene Partien kosten nur ~20 Nachrichten). Das ist
  „kein kostenpflichtiger Server“, aber ein Konto bei Cloudflare und fremde Infrastruktur.
- Reine Variante A wäre billiger im Dienst, ließe aber wie heute Mobilfunk-Paare ohne Verbindung; B macht jede
  Partie vom Dienst und seinen Grenzen abhängig.

## 3. Was bleibt vom Code – Transport-Schnittstelle

Unverändert bleiben: `net_host`, `net_client`, `net_game`, `net_view`, `net_rules`, `net_archipel`, `net_pointer`,
`net_proto`, `net_crypto`, `net_pake`, `net_code`, Lobby, Online fortsetzen. Auch `net_link.gd` bleibt fast ganz
(Anmeldung, Limits, Sperren, Packen, Sitzung); nur die Zeilen mit `ENetConnection`/`ENetPacketPeer` gehen hinter
eine Schnittstelle. Nach oben bietet `NetLink` heute: `start_host(port, code)`, `start_client(ip, port, code)`,
`send(id, msg)`, `kick`, `farewell`, `close`, `poll`, Signale `peer_ready`, `peer_left`, `received`, `link_up`,
`link_down`, dazu `last_rtt`, `rate_burst`. Das bleibt so.

Vorschlag (neue Datei je Weg, NetLink spricht nur noch mit dieser Form):

```gdscript
# net_pipe.gd – was NetLink von einer Leitung braucht (heute ENet-Kanal 0, FLAG_RELIABLE)
func poll() -> Array          # Ereignisse: ["connect", pid, herkunft], ["data", pid, bytes], ["gone", pid, grund]
func send(pid: int, bytes: PackedByteArray) -> int   # zuverlässig + geordnet, beliebige Größe (Pipe zerlegt)
func drop(pid: int, grund := 0, later := false)      # ersetzt peer_disconnect_now/_later, trägt BYE_HOST_GONE
func flush() -> void
func close() -> void
# EnetPipe  = heutiger Code (exe↔exe, ENet+DTLS, Lochstanzen) – Verhalten 1:1
# RtcPipe   = WebRTC-Datenkanal (Browser eingebaut, exe über webrtc-native), Signalisierung über den Dienst
# RelayPipe = WebSocket (wss) zum Dienst, ein Byte Kanal davor
```

`herkunft` ersetzt `get_remote_address()` für die Sperre nach falschen Codes (über den Treffpunkt kommen heute schon
alle von 127.0.0.1; bei WebRTC/Relay liefert der Dienst eine Kennung je Versuch). `online_session.gd` wählt die
Pipe: Ist eine Seite ein Browser (steht in der Treffpunkt-Nachricht), nimmt die Sitzung RtcPipe → RelayPipe, sonst
wie heute. Der Host kann mehrere Pipe-Arten gleichzeitig bedienen (exe-Gast über ENet, Browser-Gast über WebRTC).

**Welche Annahmen bricht ein Datenkanal?**

| Annahme heute (ENet) | Datenkanal / Relay | Folge |
| --- | --- | --- |
| Zuverlässig + geordnet auf Kanal 0 | zuverlässiger Kanal ist es auch (gemessen, 30/30 in Reihenfolge) | `net_crypto` (Zähler ohne Lücken) passt unverändert |
| Unzuverlässig wird nicht benutzt | unzuverlässiger Kanal geht (gemessen, 0 Verlust lokal) | dafür bräuchte `net_crypto` einen Zähler im Paket mit Fenster; erst nötig, falls Zeiger unzuverlässig gehen sollen – **nicht empfohlen**, bleibt zuverlässig |
| ENet zerlegt große Nachrichten selbst (bis 512 KB Host → Gast) | **Browser verwirft Daten:** eine 114-KB-Nachricht landete beim Godot-Empfänger nicht („Buffer full! Dropping data“, `webrtc_data_channel_js.cpp:77`), 285 KB warf Chrome „larger than max-message-size“ (Beleg `logs/raw_bb_rtc_*.txt`) | Pipe zerlegt in 16-KB-Stücke und schickt höchstens 3 je Bild; damit kamen 1 KB … 500 KB in allen Paarungen an. Heute sind Schritte 0,65–3 KB, betroffen wären nur große Anfangsstände |
| Trennung trägt eine Zahl (`BYE_HOST_GONE`) | kein Grund beim Schließen | Abschied als eigene Nachricht vor dem Schließen (`farewell` macht das schon mit `kick`) |
| ENet-Zeitablauf 12/15 s, Drossel | eigene Zeitabläufe (ICE trennt nach ~30 s) | `NetClient.DEAD_MS` (10 s Stille) regelt das schon auf Spielebene |
| Spiel läuft immer | **Browser-Tab im Hintergrund / Handy-App gewechselt:** Der Browser hält die Bildschleife an, Godot fragt die Leitung nicht mehr ab. Empfangene Daten laufen dann in denselben Puffer, der übervoll verwirft – auf dem „zuverlässigen“ Kanal. *Nicht gemessen*, folgt aus dem obigen Befund | Gast: Wiederverbinden fängt es auf (wie ein Abbruch). **Browser als Host**: Partie steht, solange sein Tab im Hintergrund ist – Hinweis in der Lobby und lieber die exe hosten lassen |

**Protokoll v3 und „Online fortsetzen“:** bleiben gleich, weil sie über NetLink liegen; im Prototyp liefen exakt
die Bytes des Spiels (Kennung `IVO1`, Version 3, Sitzungskennung, CPace-Wert, dann `seal(_pack(encode(msg)))`).
Die Version sollte trotzdem auf 4 gehen, sobald die Treffpunkt-Nachricht „ich bin ein Browser / kann WebRTC“
trägt, damit alte exe-Fassungen einen Browser-Gast sauber mit „verschiedene Spielversionen“ abweisen.
„Online fortsetzen“ ändert sich nicht: Reservierte Plätze, Kennung, `NetHost.answer(key, yes, gid)` hängen nicht
am Weg. Der Spielstand liegt beim Host; ist der Host ein Browser, liegt er in dessen IndexedDB (Löschen der
Webseiten-Daten löscht ihn).

## 4. Lokaler Prototyp (Belege)

`tools/web_touch/netz/`: `proto/` (eigenes Godot-Projekt; `scripts/net/*.gd` sind **unveränderte** Kopien der
Spiel-Dateien, Prüfsummen in `HERKUNFT.sha256`), `proto/pipe.gd` (Leitung WebRTC/Relay mit Zerlegen),
`sig.mjs` (Signalisierung + Relay auf 127.0.0.1:8378, Node ohne Zusatzpakete, WebSocket selbst implementiert, liefert
auch den Web-Export aus), `run.mjs` (Fahrplan, Chrome über `tools/web_touch/cdp.mjs`, Ports 9341+),
`internet2.mjs`, `stun_hook.mjs`. Nachmachen: `proto` mit `--export-release "Web" build/web/index.html`
exportieren, dann `node run.mjs all`. webrtc-native liegt entpackt in `proto/addons/` (per `.gitignore`
ausgeschlossen, Download in `dl/`).

Ablauf jedes Falls: Host und Gast treffen sich im Raum beim lokalen Dienst; WebRTC ohne STUN (localhost) oder
Relay; dann die Anmeldung des Spiels mit `net_pake.gd`/`net_crypto.gd`, eine verschlüsselte `join`-Nachricht,
`welcome`, 30 verschlüsselte Pings, 30 Pings auf dem unzuverlässigen Kanal, dann Host → Gast 1 KB / 16 KB / 60 KB /
200 KB / 500 KB.

| Fall (Beleg `logs/<fall>_*.txt`) | Leitung steht nach (ab „Partner da“) | Ping zuverlässig + verschlüsselt (Median) | unzuverlässig | 1 KB … 500 KB | Anmeldung (CPace je Seite) |
| --- | --- | --- | --- | --- | --- |
| `bb_rtc` Browser ↔ Browser, WebRTC | 0,9 s | 12,2 ms | 12,2 ms, 0/30 verloren | alle 5 | Gast 116 ms, Host 221 ms |
| `bb_relay` Browser ↔ Browser, Relay | sofort | 12,1 ms | 12,2 ms | alle 5 | 132 / 201 ms |
| `eb_rtc` exe-Host ↔ Browser-Gast, WebRTC | 0,7 s | 6,1 ms | 6,1 ms | alle 5 | 111 / 102 ms |
| `be_rtc` Browser-Host ↔ exe-Gast, WebRTC | 0,8 s | 6,9 ms | 6,9 ms | alle 5 | 77 / 217 ms |
| `eb_relay` exe ↔ Browser, Relay | sofort | 6,1 ms | 6,1 ms | alle 5 | 147 / 115 ms |
| `be_relay` Browser ↔ exe, Relay | sofort | 6,9 ms | 6,9 ms | alle 5 | 80 / 254 ms |
| `ee_rtc` exe ↔ exe, WebRTC (webrtc-native) | 0,05 s | 6,9 ms | 6,9 ms | alle 5 | 62 / 104 ms |
| `badcode` exe-Host ↔ Browser-Gast mit falschem Code | 0,7 s | – | – | – | Host: „OPEN FAILED → BAD_CODE“, Gast bekommt BAD_CODE |
| `raw_bb_rtc` wie `bb_rtc`, **ohne** Zerlegen | 1,0 s | 12,1 ms | 12,0 ms | nur 1/16/60 KB; 114 KB verworfen, 285 KB Ausnahme | – |

Die Pings sind lokal und hängen an der Bildrate (60 Bilder/s: Browser↔Browser ≈ 1 Bild je Seite). Der erste
`WebRTCPeerConnection` im Browser braucht ~1 s zum Anlegen (`rtc initialize`). Auf der Leitung: 1.000 B Klartext →
656 B, 500 KB → 285 KB (gepackt + verschlüsselt wie im Spiel).

Echttest, sparsam (je Lauf 1–2 Nachrichten an ntfy.sh, 1–2 STUN-Anfragen; `logs/internet_*.txt`,
`logs/internet2_*.txt`, `logs/stun_hook.txt`): ntfy-Abo aus dem Browser mit `net_board.gd` unverändert online nach
0,33 s; Senden 403 (s. o.). STUN: Browser-JS 2× srflx, Godot-Web 2× srflx nach 55 ms, exe (webrtc-native) srflx.
Offen: Im lokalen Paarlauf mit STUN meldete der Browser keine srflx-Kandidaten mehr, weil die Verbindung über die
Hausadresse schon nach 10 ms stand; ein Test über zwei echte Anschlüsse steht aus (wie heute bei exe↔exe).

Ein Fehler im eigenen Prüfcode, der Zeit kostete und im Spiel genauso passieren kann: Ein `WebRTCDataChannel`, den
man nicht festhält, wird sofort freigegeben; im Browser fehlt dann der Datenteil im Angebot und es gibt gar keine
Kandidaten. Am Desktop fällt das nicht auf.

## 5. Was zwingend einen externen Dienst braucht

| Dienst | Wofür | Kostenlose Varianten | Grenzen | Wer sieht welche IP | Konto | DSGVO |
| --- | --- | --- | --- | --- | --- | --- |
| Signalisierung | Code → Raum, SDP/ICE (~10–20 kleine Nachrichten je Beitritt) austauschen | Cloudflare Worker + Durable Object; selbst betriebener ntfy (kostet Server); ntfy.sh **nicht** (Browser darf nicht senden) | Cloudflare frei: 100.000 Anfragen/Tag je Konto, 10 ms CPU je Aufruf | Dienst: IP aller Beitretenden; Inhalte verschlüsselt (Treffpunkt-Nachrichten wie heute mit `NetMeet` verschlüsseln) | ja (Cloudflare) | Auftragsverarbeitung mit Cloudflare (AVV/DPA ist Standard), Hinweis in der Datenschutzerklärung |
| STUN | eigene öffentliche Adresse | stun.cloudflare.com (laut Cloudflare frei und unbegrenzt), stun.l.google.com | – | Betreiber: IP | nein | wie heute |
| TURN oder Relay | Paare, bei denen direkt nicht geht (Mobilfunk, strenge Netze, ~10–20 %) | Relay im selben Worker (empfohlen); Cloudflare TURN 1.000 GB/Monat frei | Relay zählt jede Nachricht gegen die 100.000/Tag; TURN braucht kurzlebige Zugangsdaten vom eigenen Dienst | Relay/TURN: IP beider Seiten und Menge der Daten, **keine Inhalte** (Ende zu Ende CPace + net_crypto) | ja | wie Signalisierung |
| Hosting der Seite | – | nicht mein Thema | | | | |

Bei WebRTC direkt sehen sich die Spieler gegenseitig die IP (wie heute bei exe↔exe). Mit Relay nicht.

## Umbau-Pakete

| Paket | Inhalt | Aufwand | Abhängig |
| --- | --- | --- | --- |
| N1 | Web-Weiche in `online_session.gd`: im Web keine Threads, kein UDP/Rundruf/UPnP/STUN-Vorlauf, klare Meldung statt Hängen (auch ohne die übrigen Pakete sinnvoll: heute hinge der Gast) | 0,5 T | – |
| N2 | `net_pipe.gd` + `EnetPipe`: ENet-Zeilen aus `net_link.gd` herausziehen, Verhalten 1:1; alle Netztests (`net_test`, `net_fuzz_test`, `net_lag_test`, `online_game_test`) müssen grün bleiben | 1,5 T | – |
| N3 | Signalisierungs-/Relay-Dienst (Worker + Durable Object): Raum aus den ersten 3 Zeichen, verschlüsselte Treffpunkt-Nachrichten wie `NetMeet`, Ratenbremse, Relay-Weiterreichen, lokale Kopie für Tests (wie `sig.mjs`) | 2 T | Entscheidung E1 |
| N4 | `RtcPipe` (Zerlegen 16 KB, Drossel je Bild, Abschied, Zeitablauf) im Spiel, Browser-Host und Browser-Gast | 1,5 T | N2, N3 |
| N5 | `RelayPipe` + Rückfall nach 8–10 s ohne WebRTC | 1 T | N3, N4 |
| N6 | exe: webrtc-native einbinden (nur für Partien mit Browser), Export-Vorgaben, Lizenzhinweise (MPL-2.0) in Mitwirkende | 1 T | E2 |
| N7 | Protokoll v4 (Treffpunkt-Nachricht nennt Fähigkeiten), gemischte Lobby (exe- und Browser-Gäste gleichzeitig), Online fortsetzen mit Browser-Host | 1,5 T | N4–N6 |
| N8 | Tests: Prototyp-Fälle als Dauertests (Chrome ohne Fenster), Hintergrund-Tab, Störer für Datenkanal, Echtlauf über zwei Anschlüsse; Doku `docs/online.md` | 2 T | alle |

Summe grob **11 Tage**. Reihenfolge: N1 → N2 (ohne Risiko, sofort) → E1 entscheiden → N3 → N4 → N5 → N6 → N7 → N8.
Nur Browser↔Browser ohne exe-Mischung: N1–N5 + N8 (≈ 8,5 T), N6 entfällt.

## Risiken

- **Hintergrund-Tab/Handy:** Browser-Host hält die Partie an, sobald sein Tab nicht vorn ist; Gäste brauchen dann
  das Wiederverbinden. Nicht gemessen; im N8 prüfen.
- **Fremder Dienst:** Wie heute bei ntfy.sh hängt das Finden an einem Anbieter (dann Cloudflare). Fällt er aus, geht
  Online im Browser gar nicht (die exe hat weiter ntfy.sh + Rundruf).
- **Gratisgrenzen:** 100.000 Anfragen/Tag reichen für Signalisierung bei sehr vielen Beitritten, im Relay-Rückfall
  aber nur für wenige Dutzend Partien am Tag. Bei Erfolg auf Steam: bezahlte Stufe (5 $/Monat) oder TURN statt Relay.
- **Langsamere Kurvenrechnung im Browser** (≈ 2×, 200–260 ms beim Host je Anmeldung): unkritisch, aber die
  Anmelde-Ratenbremse rechnet heute mit ~0,1 s.
- **Switch:** webrtc-native gibt es dort nicht; Switch ↔ Browser ginge nur über das Relay.
- **ENet bleibt Pflicht für exe↔exe**: N2 ist der einzige Eingriff in laufenden Code und muss mit den bestehenden
  Netztests abgesichert werden. Netzcode wird gerade von test_online geprüft – N2 erst danach.

## Offene Entscheidungen für Mattis (mit Empfehlung)

- **E1 Eigener kleiner Dienst für Signalisierung und Relay**, kostenlos in der Gratisstufe, aber mit Konto (z. B.
  Cloudflare) und Datenschutzhinweis. Ohne ihn gibt es kein Online im Browser, weil ntfy.sh Browser nicht senden
  lässt. *Empfehlung: ja, Cloudflare Worker.*
- **E2 Browser ↔ exe in einer Partie** (exe bekommt webrtc-native, +4 MB je Plattform) oder Browser nur unter sich.
  *Empfehlung: ja, gemischt* – das ist „volle Kompatibilität“; exe↔exe bleibt unverändert.
- **E3 Relay als Rückfall** für Mobilfunk/strenge Netze (Dienst sieht die Menge, nicht den Inhalt) oder lieber wie
  heute „klappt nicht – anderen Anschluss versuchen“. *Empfehlung: Relay als Rückfall* – gerade Touch-Spieler sind
  oft im Mobilfunk.
- **E4 Browser als Host** zulassen (mit Hinweis „Tab vorn lassen“) oder nur Gäste im Browser. *Empfehlung:
  zulassen mit Hinweis.*
