# Veröffentlichen: Seite und Dienst

**Noch nicht ausführen.** Erst nach dem Pentest-Bericht (`docs/security.md`) und Mattis' OK. Anmelden, Zugangsdaten und
Ausrollen macht nur Mattis selbst; im Repo liegen keine Schlüssel, und es dürfen auch keine hinein (`.dev.vars`,
`.env` sind in `.gitignore`).

Entscheidung Mattis (24.12.2026): Seite auf GitHub Pages (öffentliches Repo), Dienst als Cloudflare Worker.

## A. Dienst (Cloudflare Worker)

Einmalig: Node 20 oder neuer.

1. In den Ordner: `cd web/dienst`
2. Erlaubte Origin eintragen: in `wrangler.toml` unter `[vars]` `ERLAUBTE_ORIGINS` auf die echte Adresse der Seite
   setzen, exakt, ohne Schrägstrich am Ende (z. B. `https://mattism02.github.io`). Mehrere durch Komma.
3. Anmelden (öffnet den Browser, Mattis meldet sich bei Cloudflare an): `npx wrangler@4 login`
4. Optional, empfohlen: geheimes Salz für die IP-Hashes der Ratenbremse:
   `npx wrangler@4 secret put BREMSE_SALZ` und eine lange Zufallszeichenkette eingeben (nicht notieren, nicht ins Repo).
5. Ausrollen: `npx wrangler@4 deploy`. Die Ausgabe nennt die Adresse, z. B.
   `https://inselvoelker-dienst.<konto>.workers.dev`.
6. Prüfen:
   - `curl https://inselvoelker-dienst.<konto>.workers.dev/gesund` → `ok`
   - fremde Origin wird abgewiesen (erwartet `403`):
     `curl -s -o /dev/null -w "%{http_code}\n" -H "Upgrade: websocket" -H "Origin: https://boese.example" "https://inselvoelker-dienst.<konto>.workers.dev/ws?raum=iv$(printf 'a%.0s' {1..40})&rolle=host"`
7. Adresse des Dienstes ins Spiel eintragen (Konstante kommt mit RtcPipe/RelayPipe, web_touch2) und die Seite neu bauen.

Im Cloudflare-Dashboard danach nichts einschalten, was Inhalte oder Adressen protokolliert (Workers Logs/Logpush
bleiben aus; `observability` ist in `wrangler.toml` aus).

Zurücknehmen: `npx wrangler@4 delete` (löscht Worker und Räume).

## B. Seite (GitHub Pages)

Einmalig: Godot 4.8 mit Export-Vorlage „Web“, Node 22 oder neuer, Chrome (für die Prüfung).

1. Verantwortlichen eintragen: in `tools/web/datenschutz.html` die rot markierte Zeile `[Name und Kontaktadresse …]`
   durch Name und Kontaktadresse ersetzen (Klasse `offen` entfernen).
2. Bauen: `sh tools/export_web.sh --vorrat` (mit Shader-Vorrat, dauert einige Minuten). Der Export legt die
   Seitendateien dazu, setzt die SRI-Prüfsummen und bricht ab, wenn die Seite die Regeln aus `docs/security.md`
   verletzt. Ergebnis: Ordner `builds/web`.
3. Prüfen: `node tools/web/seite_pruefen.mjs` → „22 von 22 Prüfungen bestanden“. Bei FEHLER nicht veröffentlichen.
4. Veröffentlichen (Mattis, angemeldet bei GitHub), z. B. über einen eigenen Zweig nur mit den gebauten Dateien:
   ```
   git worktree add ../iv-pages --orphan gh-pages
   cp -r builds/web/. ../iv-pages/
   cd ../iv-pages && git add -A && git commit -m "Seite" && git push -u origin gh-pages
   ```
   Danach im Repo unter Settings → Pages: Quelle „Deploy from a branch“, Zweig `gh-pages`, Ordner `/`.
   Mit eigener Domain dort „Enforce HTTPS“ einschalten.
5. Prüfen im Browser: Seite öffnen, Spiel startet; in den Entwicklerwerkzeugen (Konsole) keine Zeile `CSP-Verstoss`.
6. Sobald Online im Browser kommt: Adresse des Dienstes (Teil A, Schritt 5) in `tools/web/shell.html` an
   `connect-src` anhängen (`connect-src 'self' wss://inselvoelker-dienst.<konto>.workers.dev`), neu bauen, Schritte 2–5.

Zurücknehmen: Settings → Pages → „Unpublish site“ bzw. Zweig `gh-pages` löschen.

GitHub Pages sendet keine eigenen HTTP-Köpfe; CSP und Referrer-Policy stehen deshalb als `<meta>` in der Seite, HSTS
liefert `github.io` selbst. Wer zusätzlich `frame-ancestors`, `Permissions-Policy` und `X-Content-Type-Options` will,
nimmt statt GitHub Pages Cloudflare Pages mit einer Datei `_headers` neben `index.html`:
```
/*
  Content-Security-Policy: frame-ancestors 'none'
  X-Content-Type-Options: nosniff
  Permissions-Policy: camera=(), microphone=(), geolocation=(), payment=(), usb=()
  Referrer-Policy: no-referrer
```
