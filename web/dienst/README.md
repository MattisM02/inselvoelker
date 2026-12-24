# Dienst für Online im Browser (Signalisierung + Relay)

Ein kleiner Cloudflare Worker mit Durable Object. Er bringt Host und Gäste eines Raums zusammen (WebRTC-Angebote und
-Kandidaten) und reicht im Rückfall verschlüsselte Spielpakete durch. Er sieht nur Geheimtext: Anmeldung (CPace)
und Sitzung (net_crypto) laufen Ende zu Ende zwischen den Spielern. Sicherheit, Restrisiko, Datenschutz:
`docs/security.md`. Ausrollen (macht Mattis): `docs/deploy.md`.

| Datei | Inhalt |
| --- | --- |
| `src/regeln.js` | Grenzen, Eingangsprüfung (Origin, Raum, Rolle), strenge Prüfung jeder Textnachricht |
| `src/bremse.js` | Ratenbremsen (Eimer je Verbindung, Fenster je IP-Hash) |
| `src/raum.js` | ein Raum: 1 Host, bis 4 Gäste, Weiterreichen, Zeitabläufe; unabhängig vom Transport |
| `src/worker.js` | Cloudflare: Eingang + Durable Object `RaumObjekt` (schlafend zwischen Nachrichten) |
| `lokal.mjs` | dieselbe Logik unter Node, nur 127.0.0.1, ohne Zusatzpakete, für Tests und das Spiel lokal |
| `test/` | Testreihe (Normalfall und Angriffe) |
| `wrangler.toml` | Konfiguration für Cloudflare, ohne Zugangsdaten; `wrangler.test.toml` nur für lokale Tests |

## Protokoll

Verbindung: `wss://<dienst>/ws?raum=<THEMA>&rolle=host|gast[&k=<SCHLÜSSEL>]`

- `THEMA` ist das Treffpunkt-Thema aus `net_meet.gd` (`"iv"` + 40 Hex-Zeichen), nicht der Code.
- Ein Browser muss eine erlaubte Origin schicken (`ERLAUBTE_ORIGINS`); die exe schickt keine und darf.
- `k` nur für den Host, der nach einem Abbruch in seinen Raum zurückkommt (innerhalb von 30 s).

| Richtung | Text (JSON) |
| --- | --- |
| Dienst → Host | `{"t":"raum","k":K}` nach dem Eintritt, `{"t":"peer","g":n}`, `{"t":"sig","g":n,"d":D}`, `{"t":"bye","g":n}` |
| Dienst → Gast | `{"t":"peer"}` (Host da), `{"t":"sig","d":D}`, `{"t":"warte"}` (Host kurz weg), `{"t":"da"}` |
| Host → Dienst | `{"t":"sig","g":n,"d":D}`, `{"t":"bye","g":n}` (Gast trennen), `{"t":"bye"}` (Raum schließen) |
| Gast → Dienst | `{"t":"sig","d":D}`, `{"t":"bye"}` |

`D` ist ein Objekt oder eine Zeichenkette, höchstens 16 KB je Nachricht. Andere Felder oder Typen werden
verworfen; nach 20 verworfenen Nachrichten trennt der Dienst. Binär (Relay): Der Gast schickt Rohdaten, der Host
bekommt `[g, …]`; der Host schickt `[g, …]`, der Gast bekommt die Rohdaten. Höchstens 16 KB je Stück.

Schließ-Codes: 4400 Format, 4404 kein Host im Raum, 4409 besetzt/voll (Host: neuen Code würfeln), 4410
abgelaufen, 4429 Ratenbremse, 4499 Host kam nicht zurück, 1009 zu groß.

## Lokal

```sh
node web/dienst/lokal.mjs 8787 http://127.0.0.1:8080     # Dienst auf ws://127.0.0.1:8787/ws
node --test "web/dienst/test/*.test.mjs"                 # Testreihe gegen die lokale Kopie
```

Den echten Worker lokal (workerd, ohne Konto und ohne Anmeldung) prüfen:

```sh
cd web/dienst
npx wrangler@4 dev --config wrangler.test.toml --local --ip 127.0.0.1 --port 8789
DIENST_PORT=8789 node --test "test/*.test.mjs"           # dieselbe Testreihe gegen workerd
```
