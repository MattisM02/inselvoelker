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

Folgt mit Teil 2 (eigener PR): Bauen mit Godot-Export „Web“, Prüfen der CSP im Browser, Ausrollen über einen eigenen
Zweig `gh-pages` oder GitHub Actions. Hinweis: GitHub Pages erlaubt keine eigenen HTTP-Köpfe; CSP und
Referrer-Policy kommen deshalb als `<meta>` in die Seite, HSTS liefert github.io selbst.
