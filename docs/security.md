# Sicherheit: Web-Seite und Online im Browser

Stand 24.12.2026. Gilt nur für Inselvölkers eigene Seite (GitHub Pages) und den eigenen Signalisierungs-/Relay-Dienst
(Cloudflare Worker, `web/dienst/`). Angegriffen wurde ausschließlich ein lokal gestarteter Build auf 127.0.0.1.
Nichts ist ausgerollt; die Schritte dafür stehen in `docs/deploy.md` und werden von Mattis ausgeführt.
Sicherheit des Spielprotokolls selbst (CPace, net_crypto, Host prüft alles): `docs/online.md`, „Sicherheit im Einzelnen“.

## 1. Angriffsflächen

| Fläche | Wer kommt heran | Was dort liegt |
| --- | --- | --- |
| Statische Seite (GitHub Pages) | jeder im Netz | Spiel als WebAssembly + `.pck`, Startskript, Datenschutzseite. Keine Geheimnisse, kein Konto, keine Formulare |
| Dienst `wss://…/ws` (Worker) | jeder im Netz | Räume (Treffpunkte), Weiterreichen von Signalen und Relay-Paketen; nur Geheimtext |
| Treffpunkt-Raum | jeder, der die ersten 3 Zeichen eines Codes rät (24.389 Räume) | er kann eintreten, sieht aber nur verschlüsselte Treffpunkt-Nachrichten; den Code prüft erst der Host (CPace) |
| Spielprotokoll über den Dienst | Gast mit oder ohne richtigen Code | dieselbe Anmeldung und dieselben Prüfungen wie exe↔exe |
| Browser des Spielers | Seite selbst, Erweiterungen | Spielstände in IndexedDB (`user://`), Wiederverbinden-Kennung |

## 2. Dienst (Teil 1, `web/dienst/`)

Grundlage war der Prototyp `tools/web_touch/netz/sig.mjs` (Zweig `MattisM02/web_touch_prototyp`). Der Dienst ist neu
geschrieben; die Logik (`src/raum.js`, `src/regeln.js`) ist für Cloudflare und die lokale Kopie (`lokal.mjs`) dieselbe.

Maßnahmen:

- **Nur gültige Räume:** Raumname muss das Treffpunkt-Thema aus `net_meet.gd` sein (`iv` + 40 Hex). Der Dienst lernt
  so weder den Code noch dessen Anfang. Alles andere: 400.
- **Origin streng:** Browser nur mit exakt erlaubter Origin (`ERLAUBTE_ORIGINS`, kein Präfix-/Endungsvergleich);
  ohne Origin-Kopf (exe) zugelassen, das kann ein Browser nicht vortäuschen. Keine CORS-Köpfe, der Dienst hat keine
  lesbaren HTTP-Antworten außer `ok` auf `/gesund`.
- **Eingaben streng (Schema):** Nur `sig`/`bye` mit genau den erlaubten Feldern, `g` ganzzahlig 1–4, `d` Objekt oder
  Text, Tiefe ≤ 6, ≤ 16 KB. Gast darf kein `g` setzen, kann also nur den Host erreichen; Gäste sehen einander nicht.
  20 verworfene Nachrichten → getrennt.
- **Größe:** Text ≤ 16 KB, Relay-Stück ≤ 16 KB + 1 Byte. Die lokale Kopie prüft die Längenangabe im Rahmenkopf, bevor
  sie Speicher reserviert; in Produktion rahmt Cloudflare.
- **Ratenbremse:** je Verbindung 60 Nachrichten/s (Stoß 200) und 256 KB/s (Stoß 1 MB); je IP 20 neue Verbindungen/min
  und 3 neue Räume/min (Cloudflare-Bindung `ratelimits`, lokal: 20/min, 6 je 10 min).
- **Kein Übernehmen:** Ein Raum hat genau einen Host. Ein zweiter Host bekommt 4409 („besetzt“; das Spiel würfelt einen
  neuen Code). Nach einem Abbruch kommt nur der Host mit seinem Schlüssel `k` (128 Bit, vom Dienst vergeben,
  Vergleich in konstanter Zeit) binnen 30 s zurück.
- **Kurze Lebensdauer:** Raum höchstens 4 h, 10 min ohne Verkehr oder 15 min Host ohne Gast → zu; Host weg > 30 s → zu.
- **Keine Inhalte, keine Adressen:** Nachrichten werden sofort weitergereicht, nie gespeichert. Gespeichert (Durable
  Object, bis der Raum zu ist) werden nur Erstellzeit, Schlüssel `k`, „Host weg seit“ und letzter Verkehr (minutengenau).
  Die IP wird nur als Tages-Hash für die Ratenbremse benutzt; der Worker loggt nichts (`observability` aus).
- **Keine Weiterleitung:** Der Dienst hat keine einzige Weiterleitung und keine Ziel-Parameter.
- **Kosten im Griff:** Zustand wird nur bei echter Änderung geschrieben und der Wecker nur früher gestellt (sonst
  hätte jedes Relay-Stück einen Schreibzugriff gekostet; Befund beim Test gegen workerd).

Tests: `node --test "web/dienst/test/*.test.mjs"` (19 Fälle, auch in der CI als Job `web`), dieselbe Reihe gegen den
echten Worker unter `wrangler dev` (workerd, ohne Konto): 17 grün, 2 nur für die lokale Rahmung.

## 2b. Seite (Teil 2, `tools/web/`)

Die Seite ist reine Auslieferung von Dateien: kein Konto, kein Formular, keine Geheimnisse. Die Gefahr ist eingeschleustes
Skript (z. B. über eine verfälschte Datei oder eine spätere Lücke), darum:

- **Inhaltsrichtlinie (CSP) als `<meta>`** in `tools/web/shell.html`: `default-src 'self'; script-src 'self'
  'wasm-unsafe-eval'; style-src 'self'; img-src 'self' data: blob:; media-src 'self' blob:; font-src 'self';
  connect-src 'self'; worker-src 'self' blob:; object-src 'none'; base-uri 'none'; form-action 'none'`.
  Kein `unsafe-inline`, kein `unsafe-eval`; `wasm-unsafe-eval` braucht die Engine für WebAssembly.
- **Keine eingebetteten Skripte und Stile:** Startskript → `iv_start.js`, Stile → `iv_seite.css`. Die Werte des
  Exports (`$GODOT_CONFIG`) stehen als nie ausgeführter Datenblock `<script type="application/json">`.
- **Kein eval aus dem Spiel:** `web_env.gd` und `web_musik.gd` riefen `JavaScriptBridge.eval` mit JS-Text auf (hätte
  `unsafe-eval` erzwungen). Jetzt bietet die Seite feste Funktionen in `window.ivWeb` (`iv_web.js`, eingefroren:
  `privatStand`, `sperren`, `freigeben`, `verdeckt`, `ordner`, `bereit`); fehlt `ivWeb`, bleibt alles still aus.
- **SRI:** `tools/web/seite_sichern.mjs` (läuft in `tools/export_web.sh`) setzt `integrity="sha384-…"` an jedes Skript
  und jedes Stylesheet der Startseite und bricht den Export ab, wenn eingebettete Skripte/Stile, `style=`/`on…=`,
  fremde Adressen, eine zu weite CSP, die fehlende Referrer-Regel oder etwas Schlüsselartiges (Token-Muster) in den
  ausgelieferten Textdateien stehen.
- **Keine fremden CDNs:** Alles kommt vom eigenen Server; Schriften stecken im `.pck`.
- **`Referrer-Policy`:** `<meta name="referrer" content="no-referrer">`.
- **Startargumente über die Adresse** (`?arg=`) nur auf 127.0.0.1/localhost (Testhilfe), sonst wirkungslos.
- **Datenschutzseite** `datenschutz.html` (eigene, noch strengere CSP), verlinkt aus dem Ladebild.

Grenzen von GitHub Pages: keine eigenen HTTP-Köpfe. `frame-ancestors` (Schutz vor Einrahmen/Clickjacking),
`Permissions-Policy` und `X-Content-Type-Options` gehen nur als Kopf und fehlen dort; HSTS liefert `github.io` selbst
(mit eigener Domain: „Enforce HTTPS“ einschalten). Clickjacking hat hier wenig Ziel (keine Konten, keine Käufe).
Wer die Köpfe will: später Cloudflare Pages statt GitHub Pages, eine `_headers`-Datei genügt (siehe `docs/deploy.md`).
SRI gegen Dateien vom selben Server schützt vor teilweise verfälschter Auslieferung, nicht vor einem Angreifer, der
auch `index.html` ändern kann; `index.pck`/`index.wasm` lädt die Engine per `fetch` ohne SRI.

Prüfung: `node tools/web/seite_pruefen.mjs` (nach `sh tools/export_web.sh`) startet einen eigenen Server nur auf
127.0.0.1, öffnet die Seite in einem frischen Chrome und greift sie an; dazu in der CI (`web.yml`) als Schritt
„Seite angreifen (lokal)“, und die ganze Autoplay-Partie läuft dort mit `--verbiete=CSP-Verstoss`.

## 3. Selbst-Pentest (lokal, vorher → nachher)

„Vorher“ = Prototyp `sig.mjs` auf 127.0.0.1:8378, „nachher“ = `web/dienst` (lokal.mjs und workerd).

| Prüfung (OWASP-nah) | vorher | nachher |
| --- | --- | --- |
| Fremde Origin (Cross-Site-WebSocket-Hijacking) | angenommen (101) | 403 |
| Ähnliche Origin (`seite.example.boese.example`) | angenommen | 403 |
| Beliebiger Raumname / Injection (`<script>…'; DROP`) | angenommen, ungefiltert ins Log geschrieben | 400; Räume nur `iv`+Hex, nie geloggt |
| Fremde Parameter, doppelte Parameter | – (nicht geprüft) | 400 |
| Dritter Teilnehmer im Raum | übernimmt die Gast-Rolle (bekommt `peer`) | höchstens 1 Host + 4 Gäste, getrennte Kennungen; 2. Host 4409 |
| Gast spricht anderen Gast an | – | unmöglich (kein `g` für Gäste, Binär nur zum Host) |
| Fremde/zusätzliche Felder | unverändert durchgereicht | verworfen, nach 20 getrennt |
| Flut (2.000 Nachrichten am Stück) | alle 2.001 durchgereicht | getrennt mit 4429 |
| Zu große Nachricht (5 MB) | durchgereicht | getrennt (1009) |
| Längenangabe 2^40 im Rahmenkopf | Verbindung bleibt offen, Puffer wächst | sofort 1009 |
| Unmaskierter Rahmen, Stückelung ohne Anfang | angenommen | 1002 |
| Neue Verbindungen/Räume je IP | unbegrenzt | 429 ab Grenze |
| Host-Übernahme nach Abbruch | – | nur mit Schlüssel `k` binnen 30 s |
| Offene Weiterleitung | keine | keine (geprüft: kein `Location`, kein 3xx) |
| CORS | keine Köpfe | keine Köpfe |
| Sicherheitsköpfe am Dienst | keine | `nosniff`, `no-store`, `Referrer-Policy`, CSP `default-src 'none'`, HSTS |
| IP im Log | ja („von 127.0.0.1“) | nein |
| Pfad-Ausbruch bei Dateiauslieferung | 404 (sicher) | Dienst liefert keine Dateien |
| Raum läuft ewig | ja | 30 s / 10 min / 15 min / 4 h |

### Seite (Teil 2)

„Vorher“ = Web-Export von `main` vor Teil 2, „nachher“ = dieser Stand; beide mit `tools/web/seite_pruefen.mjs` auf
127.0.0.1 in Chrome (frisches Profil). Ergebnis: vorher 7 von 22, nachher 22 von 22.

| Prüfung | vorher | nachher |
| --- | --- | --- |
| Spiel startet, Ladebild weg, Musik nachgeladen | ja | ja |
| Kein CSP-Verstoß im Spiel (Start; in der CI ganze Partie) | – (keine CSP) | keiner |
| Eingeschleustes `<script>` mit Inhalt | ausgeführt | blockiert |
| `eval`, `new Function`, `setTimeout("…")` | erlaubt | `EvalError` / blockiert |
| Skript von fremdem Server | ausgeführt | blockiert |
| `fetch` zu fremdem Server (Daten abziehen) | erlaubt | blockiert |
| Eingeschleuster `<style>` | wirkt | blockiert |
| `onclick=`-Attribut | ausgeführt | blockiert |
| `data:`-Rahmen greift auf die Seite zu | nein (eigener Ursprung) | nein, zusätzlich blockiert |
| Schnittstelle fürs Spiel verbiegen | – (Spiel führte JS-Text aus) | `ivWeb` eingefroren |
| Verfälschtes Skript ausgeliefert | – (kein SRI) | Browser lädt es nicht (SRI) |
| `?arg=` unter fremdem Namen (`spiel.test`) | wirkungslos | wirkungslos (Gegenprobe lokal: wirkt) |
| Referrer an fremde Seiten | Herkunft (Browser-Standard) | `no-referrer` |
| Datenschutzseite | fehlt | vorhanden, verlinkt |
| Schlüssel/Tokens im Export | keine gefunden | keine (Prüfung bricht den Export sonst ab) |

### Spielprotokoll über den Browser-Weg (Teil 3)

`tests/web_weg_test.gd` (Reihe `netz_browserweg`, 45 Prüfungen, mit 5 Seeds grün) ergänzt `tests/net_fuzz_test.gd`
(kaputte Anmeldungen, Rohdaten, gefälschte Aktionen, Flut über ENet) um das, was über den Dienst anders ist. Host und Gast
laufen dabei nicht über ENet, sondern über eine Relay-Leitung `RelayPipe` (Schnittstelle wie `net_pipe_enet.gd`). Sie
verhält sich wie ein Raum von `web/dienst`: alle Gäste unter einer Adresse, höchstens 4, Stücke über 16 KB + 1 trennen.
Außerdem kann die Leitung böswillig sein (mitschneiden, verdoppeln, vertauschen, verlieren, Bytes ändern). Sobald es
RelayPipe/RtcPipe von web_touch2 gibt, läuft dieselbe Reihe gegen die echte Leitung.

| Angriff über den Dienst | Ergebnis |
| --- | --- |
| Mitschnitt des ganzen Verkehrs (Anmeldung, Lobby, Partie) | kein Klartext: weder Name, Code, Nachrichtentyp noch Karten |
| Kartenleck an den Gast | fremde Entwicklungskarten nur als `hidden`, keine Kartenart im Zustand des Gastes |
| Falscher Code (5×) | jedes Mal „Code passt nicht“, kein Eintritt; danach Sperre der Dienst-Adresse |
| Richtiger Code während der Sperre | „gleich noch einmal“; nach Ablauf (60 s) kommt er herein |
| Pakete verdoppelt, vertauscht, 10 % verloren (laufende Partie) | jede Nachricht genau einmal, in Reihenfolge |
| Alte Pakete doppelt eingespielt (Wiederholungsangriff) | keine Nachricht ein zweites Mal, Zustand gleich |
| Ein Byte in einem Paket des Gastes verändert | Gast getrennt, beim Host kommt nichts an |
| Müll (0 B bis 16 KB + 1, je 5×), dann ehrlicher Gast | nichts bleibt hängen, Gast kommt herein |
| Gefälschte Züge außerhalb des eigenen Zugs | alle abgelehnt, Zustand gleich, Verbindung bleibt |
| Flut (2.000 Nachrichten) | getrennt, Host-Durchlauf unter 200 ms |
| Fünfter Gast im vollen Raum | abgewiesen; danach kommt ein ehrlicher Gast herein |

Gegenprobe: Mit abgeschalteter Code-Sperre (`_note_fail`) schlagen 3 Prüfungen fehl, die Reihe erkennt das also.

## 4. Restrisiko

- **Böser Dienst verdoppelt die Anmeldung:** Eine doppelte alte Anmeldung (Format von Protokoll 3) nach der
  Schlüsselphase trennt den Gast (`net_link.gd`, `_host_frame`). Damit lässt sich nur der Beitritt verhindern; das
  kann ein böser Dienst durch Wegwerfen ohnehin. Ein WebSocket verdoppelt nie. web_touch2 behebt es im PR mit
  `start_host_on`/`start_client_on`: Eine wohlgeformte alte Anmeldung wird übergangen, und eine Relay-Leitung schickt
  sie gar nicht (`has_legacy()` = false). Danach darf `test_bad_weg` das Chaos schon während der Anmeldung zuschalten.
- **Sperre trifft auch Freunde:** Über den Dienst kommen alle Gäste unter einer Adresse an. Wer 5 falsche Codes
  schickt, sperrt den Raum für 60 s auch für ehrliche Gäste. Das ist wie heute über den Treffpunkt (127.0.0.1) und
  bewusst so: Raten bleibt bei 5 Versuchen je Minute.

- **Raum-Besetzen:** Es gibt nur 24.389 Treffpunkte. Wer viele Adressen hat, könnte viele Räume belegen; das Spiel
  würfelt dann einen neuen Code. Bremse: 3 neue Räume/min je IP; ein Raum ohne Gast schließt nach 15 min. Echte
  Abhilfe nur mit mehr Code-Zeichen im Raum (schwächt den Schutz gegen Mitschnitt, siehe `net_meet.gd`) – bewusst nicht.
- **Online-Raten des Codes über den Dienst:** Der Dienst kann den Code nicht prüfen; das macht der Host per CPace
  (ein Versuch je Anmeldung). Über den Dienst kommen alle Gäste mit derselben „Adresse“ beim Host an; die Sperre in
  `net_link.gd` muss deshalb auf dem Browser-Weg die Gesamtgrenze (`MAX_FAILS_ALL`) nutzen, nicht die Kennung `g`
  (die wird wiederverwendet). An web_touch2 für RtcPipe/RelayPipe weitergegeben.
- **Ratenbremse je Ort:** Cloudflares `ratelimits` zählt je Rechenzentrum, nicht weltweit. Für Missbrauch aus einem
  verteilten Netz reicht das nicht; dagegen helfen nur die Raumgrenzen und die Lebensdauer.
- **Gratisstufe:** 100.000 Anfragen/Tag (jede WebSocket-Nachricht an ein Durable Object zählt). Wer das gezielt
  ausschöpft, legt Online im Browser bis Mitternacht (UTC) still; die exe ist nicht betroffen.
- **Ausfall von Cloudflare:** Online im Browser geht dann nicht; die exe hat weiter ntfy.sh + Rundruf.
- **IP-Sichtbarkeit bei WebRTC direkt:** Die Spieler sehen gegenseitig ihre IP (wie exe↔exe). Mit Relay nicht.

## 5. Datenschutz

Was wer sieht – Grundlage für die Datenschutzseite `tools/web/datenschutz.html`:

| Stelle | Sieht | Speichert |
| --- | --- | --- |
| GitHub Pages (Seite) | IP, Browser-Kennung beim Laden | GitHub-Protokolle nach deren Regeln |
| Cloudflare (Dienst) | IP beim Verbinden, Menge der Daten | nichts vom Dienst; Cloudflare selbst nach deren Regeln (Auftragsverarbeitung) |
| STUN (stun.cloudflare.com) | IP | – |
| Mitspieler bei WebRTC direkt | IP | – |
| Mitspieler bei Relay | nichts von der IP | – |
| Browser des Spielers | Spielstände, Name, Wiederverbinden-Kennung | lokal (IndexedDB), bis zum Löschen der Webseitendaten |

Keine Cookies, keine Analyse, keine Werbung, keine Konten.

## 6. Offen (eigene PRs)

- Sobald der Dienst eine Adresse hat: `connect-src` in `tools/web/shell.html` um genau
  `wss://inselvoelker-dienst.<konto>.workers.dev` erweitern (sonst blockiert die CSP die Verbindung), Test in
  `seite_pruefen.mjs` anpassen.
- Datenschutzseite: Verantwortlicher (Name, Kontakt) trägt Mattis vor der Veröffentlichung ein; ob ein Impressum nötig
  ist, entscheidet Mattis (keine Rechtsberatung).
- Sobald RelayPipe/RtcPipe stehen (N4/N5): `tests/web_weg_test.gd` auf die echte Leitung umstellen (Einstieg wie
  `start_host_on(pipe, code)`, mit web_touch2 abgesprochen).
- Veröffentlichung: erst nach diesem Bericht und Mattis' OK.
