# Inselvölker im Browser

Stand 24.12.2026. Befund und Plan: `entwuerfe/web_touch/plan.md` (Phase 1). Nichts ist veröffentlicht; alles wird nur lokal geprüft.

## Bauen und ansehen

- `sh tools/export_web.sh` schreibt nach `builds/web` (Vorgabe „Web“, ein Faden, Renderer Compatibility/WebGL 2).
- `python -m http.server 8377 --bind 127.0.0.1 --directory builds/web`, dann `http://127.0.0.1:8377/`.

## Was im Browser anders ist

Alles hängt an `scripts/platform/web_env.gd` (`WebEnv.is_web()`); unter Windows ist nichts davon aktiv. Tests schalten den Browser mit `WebEnv.force = 1` ein.

| Fall | Windows | Browser |
| --- | --- | --- |
| Hauptmenü | Optionen und Spiel beenden nebeneinander | kein „Spiel beenden“, Optionen in voller Breite; Zurück im Hauptmenü tut nichts |
| Pausemenü | mit „Spiel beenden“ | ohne (man schließt den Tab) |
| Online spielen | Hosten, Fortsetzen, Beitreten | Tafel mit der Meldung, dass Online im Browser noch nicht geht (kein UDP, keine Fäden) |
| Fenstermodus | Fenster, Vollbild, randlos; F11 | Fenster oder Vollbild; beim Start immer Fenster (Browser erlauben Vollbild nur nach Klick oder Taste); F11 gehört dem Browser |
| Esc im Vollbild | Zurück/Pause | Chrome/Edge: Esc kommt im Spiel an, langes Halten verlässt das Vollbild (Keyboard Lock). Andere Browser: Esc verlässt das Vollbild, die Optionen zeigen danach wieder „Fenster“ |
| Grafik-Optionen | mit Auflösung und VSync | ohne beide (bestimmt der Tab) |
| Tab im Hintergrund | Fokusverlust pausiert lokal | dasselbe, dazu Ton aus, solange der Tab verdeckt ist |
| Privates Fenster | – | Hinweis unten links im Hauptmenü: Spielstände gehen beim Schließen verloren (Erkennung nach bestem Wissen je Browser) |
| Hochformat | – | Tafel „Bitte Gerät drehen“ (am Rechner „Bitte Fenster breiter ziehen“), `scripts/ui/rotate_notice.gd`; im Vollbild hält das Handy das Querformat fest |

Spielstände, Optionen und Erfolge liegen im Speicher des Browsers (IndexedDB) und bleiben über Neuladen erhalten.
