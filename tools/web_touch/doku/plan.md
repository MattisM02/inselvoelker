# Inselvölker im Browser und per Touch – Befund und Plan (Phase 1)

Stand 24.12.2026. Alles nur lokal gemessen (Chrome auf diesem Rechner, Server auf 127.0.0.1). Nichts veröffentlicht, kein Konto, kein Dienst angelegt.

Auftrag von Mattis: „Ich will das Spiel über Web mit anderen spielen können, auch über Touch. Volle Kompatibilität.“

## Kurzfassung

| Teil | Stand heute | Urteil |
| --- | --- | --- |
| Spiel läuft im Browser | ja, ganze Partie gegen Computer mit Speichern, Laden, Sieg, 0 Fehler | machbar, Vorbereitung ist als PR #391 unterwegs |
| Erster Start | Seite steht 35–45 s still (Shader), danach flüssig | muss vor einer Veröffentlichung behoben werden |
| Aussehen | Farben blasser als unter Windows | eigener Abgleich nötig |
| Touch | Tippen auf Knöpfe geht; Zwei-Finger-Zoom/Drehen fehlen, Schrift und Knöpfe am Handy zu klein, Hochformat unbrauchbar | Umbau nötig (siehe Abschnitt Touch) |
| Online im Browser | „Online hosten“ fällt im Browser still ins Hauptmenü zurück | Umbau nötig (siehe Abschnitt Online) |

## 1. Web-Export: was gemessen wurde

Export: Godot 4.8, Vorgabe „Web“, Einzel-Thread (braucht keine besonderen Kopfzeilen des Servers, läuft damit auch auf GitHub Pages und itch.io). Renderer im Browser ist immer „Compatibility“ (WebGL 2).

| Punkt | Messung | Folge |
| --- | --- | --- |
| Start überhaupt | Brach zweimal: (1) Ladefaden startet ohne Threads nie, Start hing für immer; (2) `baked.gd` nannte `RenderingDevice`, das es im Web nicht gibt, kein Skript lud | beides behoben in PR #391, Windows unverändert |
| Ganze Partie | `--qa-autoplay` im Browser: Partie gegen 3 Computer, Speichern in Runde 21, Laden „Stand identisch“, Sieg in Runde 71, 0 Fehler/Warnungen in der Konsole | Regeln, Computer, Speichern laufen |
| Archipel | startet und läuft (von Hand über das Menü gestartet), 9,8 s Stillstand beim Partiestart | läuft, gleicher Shader-Befund |
| Erster Start | 34 s Stillstand bis zum Menü, davon 30 s Shader (105 Programme, je ~285 ms beim Linken); mit Partiestart zusammen ~45 s | größter Mangel |
| Zweiter Start | ~3 s bis zum Menü, ~12 s Stillstand in Summe bis in die Partie (Shader liegen dann im Browser-Speicher) | gut |
| Bildrate | 52–70 Bilder/s in der Partie, einzelne Hänger 200–300 ms (Computer denkt ohne eigenen Faden), 8,8 s Stillstand beim ersten Sieg-Bild | auf diesem Rechner (RTX 3080) gemessen, nicht auf Laptop/Handy |
| Schwaches Gerät (CPU 4-fach gebremst, Grafikkarte ungebremst) | 14–16 Bilder/s, erster Start 55 s Stillstand, 149 Hänger von 0,1–1 s; Partie läuft trotzdem fehlerfrei bis zum Sieg | das Spiel braucht je Bild viel Rechenzeit auf dem einen Faden; für Handy und schwache Laptops muss das runter |
| Größe | wasm 32,0 MB (gepackt 9,6 MB) + Daten 41,1 MB (kaum packbar) = rund 50 MB Download | 23,6 MB davon sind Musik |
| Arbeitsspeicher | Browser-Tab 786 MB + Grafikprozess 383 MB (Archipel-Partie) | für ältere Handys zu viel, auf echtem Gerät prüfen |
| Speicherstände | liegen im Browser (IndexedDB): Optionen, Erfolge, Statistik, Spielstände, Shader-Speicher | bleiben über Neuladen erhalten; weg bei privatem Fenster oder „Websitedaten löschen“ |
| Ton | Ausgang läuft, Pegel gemessen (Spitze 0,13–0,31) | geht; Browser erlauben Ton erst nach dem ersten Tippen/Klick |
| Aussehen | Vergleich `renderer/vergleich_spiel.png`: im Web-Renderer heller und blasser, Land wirkt ausgewaschen | Licht/Sättigung für den Web-Renderer eigens einstellen |
| „Spiel beenden“ | steht im Browser im Menü | im Browser ausblenden |
| Esc | Im Vollbild nimmt der Browser Esc zum Verlassen des Vollbilds; im Spiel ist Esc Pause/Zurück | am Rechner im Fenster unkritisch, im Vollbild eigener Knopf nötig |
| Tab im Hintergrund | Browser halten ein Spiel in einem verdeckten Tab an | ein Browser als Gastgeber friert die Partie für alle ein, sobald er den Tab wechselt |

Nicht gemessen (geht nur mit echten Geräten): Bildrate und Speicher auf mittlerem Laptop, Android-Handy, iPhone/iPad (Safari), Controller im Browser.

## 2. Touch

Ganzer Befund mit Messwerten: `touch/befund.md` (21 Bildschirme × 6 Fenstergrößen, Rohdaten in `touch/messung/`, 30 Bilder in `touch/bilder/`).

- Tippen geht heute überall, wo die Maus geht (Godot macht aus dem ersten Finger einen Linksklick): Menü, Lobby-Beitritt, Aktionsleiste, Handel, Würfeln, Zugwechsel.
- Eigenen Touch-Code gibt es nicht. Zwei-Finger-Zoom und -Drehen fehlen ganz (gemessen: Zoom bleibt 1,00).
- Größe ist das Hauptproblem: Handy quer (844×390) hat Maßstab 0,54. 299 von 370 Zielen sind kleiner als 44 px, Brett-Ecken im Mittel 26×22 px, Tastenzeile 13 px hoch, kleinste Schrift 8 px.
- Hochformat ist unbenutzbar (Maßstab 0,3, Schrift 4,6 px).
- Ein Tippen aufs Brett baut sofort. Mit der Maus sieht man vorher die Vorschau, mit dem Finger nicht.
- Die Tastenzeile zeigt bei Touch weiter Tastenbilder (Enter, Esc).

| Paket | Inhalt | Aufwand |
| --- | --- | --- |
| T1 | Geräteart „Touch“: keine Tastenbilder, Hinweise als antippbare Knöpfe, „Tippen“ statt „A drücken“ | 2 T |
| T2 | Brett-Gesten: Zwei-Finger-Zoom und -Drehen, Doppeltippen = Gesamtansicht, Tippen markiert und zweites Tippen baut, größerer Trefferradius | 2 T |
| T3 | Handy-Größen: bei kleinem Bildschirm alles größer, Tafeln nachziehen | 4 T |
| T4 | Hochformat: Tafel „Bitte Gerät drehen“ | 0,5 T |
| T5 | Texteingabe: Tasten für Name/Code größer, Einladungslink mit Code in der Adresse | 1 T |

Summe grob 9,5 Tage. Alles wird nur aktiv, wenn wirklich ein Finger tippt; Windows und Controller bleiben unverändert.

## 3. Online im Browser

Ganzer Befund mit Belegen: `netz/befund.md`, Prototyp: `tools/web_touch/netz/` (nicht im Spiel eingehängt, nicht committet).

- Im Browser gibt es kein UDP, also kein ENet, kein Lochstanzen, keinen Rundruf im WLAN, kein UPnP. Die heutige Verbindungsschicht fällt dort ganz weg.
- Alles darüber läuft im Browser unverändert und ist im Prototyp gemessen: Schlüsselaustausch mit dem 6-stelligen Code, Verschlüsselung, Protokoll v3. Paarungen Browser↔Browser, exe↔Browser in beide Richtungen (exe mit der Zusatzbibliothek webrtc-native 1.2.2), exe↔exe; ein falscher Code wird abgewiesen.
- Der heutige Treffpunkt ntfy.sh lässt aus dem Browser kein Senden zu (gemessen: 403 „blocked“). Ohne einen eigenen kleinen Dienst gibt es deshalb kein Online im Browser.
- Empfohlener Weg: WebRTC-Datenkanal direkt zwischen den Spielern, ein WebSocket-Relay als Rückfall, beides über einen kleinen Dienst (z. B. Cloudflare Worker, Gratisstufe, Konto nötig). exe↔exe bleibt bei ENet wie heute.
- Ein Browser als Gastgeber hält die Partie an, sobald sein Tab nicht vorn ist. Nicht gemessen.

| Paket | Inhalt | Aufwand |
| --- | --- | --- |
| N1 | Im Web keine Threads/UDP, klare Meldung statt stillem Rückfall | 0,5 T |
| N2 | Leitung aus `net_link.gd` herausziehen (ENet-Verhalten 1:1, alle Netztests grün) | 1,5 T |
| N3 | Signalisierungs- und Relay-Dienst, lokale Kopie für Tests | 2 T |
| N4 | WebRTC-Leitung im Spiel (Browser als Host und Gast) | 1,5 T |
| N5 | Relay-Leitung und Rückfall | 1 T |
| N6 | exe bekommt webrtc-native (nur für Partien mit Browser) | 1 T |
| N7 | Protokoll v4, gemischte Lobby, Online fortsetzen mit Browser-Host | 1,5 T |
| N8 | Dauertests, Hintergrund-Tab, Echtlauf über zwei Anschlüsse, Doku | 2 T |

Summe grob 11 Tage. N2 greift in laufenden Netzcode ein und kommt erst, wenn test_online fertig ist.

## 4. Was zwingend einen fremden Dienst braucht

| Zweck | Kostenlose Variante | Grenzen | Konto | Wer sieht was |
| --- | --- | --- | --- | --- |
| Seite ausliefern | GitHub Pages (Repo ist öffentlich) | 1 GB je Seite, 100 GB Verkehr im Monat (weiche Grenze, rund 2.000 Erstbesuche à 50 MB); laut Bedingungen nicht für Verkauf/Geschäft gedacht | vorhanden | GitHub sieht die IP der Besucher |
| Seite ausliefern, Alternative | itch.io (Spieleseite, auch für späteren Verkauf erlaubt) | Konto nötig; Grenzen für Dateigrößen vor dem Hochladen prüfen | neu | itch.io sieht die IP |
| Seite ausliefern, scheidet aus | Cloudflare Pages | höchstens 25 MiB je Datei; wasm (32 MB) und Daten (41 MB) sind größer | – | – |
| Signalisierung + Relay | Cloudflare Worker, Gratisstufe | 100.000 Anfragen am Tag; im Relay-Rückfall nur wenige Dutzend Partien am Tag, sonst 5 $/Monat | neu | IP aller Beitretenden, keine Inhalte |
| Eigene Adresse erfahren (STUN) | stun.cloudflare.com, stun.l.google.com (wie heute) | – | nein | IP |
| Weiterleitung statt Relay (TURN) | Cloudflare, 1.000 GB im Monat frei | braucht den eigenen Dienst für Zugangsdaten | ja | IP beider Seiten, keine Inhalte |

Bei direkter Verbindung sehen sich die Spieler gegenseitig die IP, wie heute zwischen zwei exe. Für die Dienste braucht die Seite einen Datenschutzhinweis.

## 5. Pakete Web (zusätzlich zu Touch T1–T5 und Online N1–N8)

| Paket | Inhalt | Aufwand |
| --- | --- | --- |
| W1 | Erster Start: Ladebild mit Fortschritt, Shader in Portionen statt 30 s am Stück, Brett hinter dem Menü erst danach; Ziel unter 10 s bis zum Menü | 2–3 T, unsicher |
| W2 | Aussehen: Licht, Sättigung, Kontrast für den Web-Renderer an Windows angleichen (Vergleichsbilder) | 1 T |
| W3 | Größe: Musik nachladen statt im ersten Download (50 MB → rund 27 MB) | 1 T |
| W4 | Leistung und Speicher: Rechenzeit je Bild messen und senken, Auflösung am Handy begrenzen, Texturformat für Handys prüfen | 2–3 T, unsicher |
| W5 | Browser-Eigenheiten: „Spiel beenden“ weg, Vollbild-Knopf und Esc, Hinweis bei privatem Fenster, Verhalten im Hintergrund-Tab | 1 T |
| W6 | Web-Build in die CI, Autoplay-Prüfung im Browser als Dauertest, Test auf echten Geräten | 1,5 T |

Summe grob 9–10 Tage. Insgesamt mit Touch und Online rund 30 Arbeitstage.

## 6. Reihenfolge

1. W5, N1, T4 (klein, ohne Risiko, machen den Web-Build ehrlich benutzbar)
2. W1, W2, W3 (Einzelspiel im Browser am Rechner vorzeigbar)
3. T1, T2 (Tablet und Rechner mit Touch spielbar)
4. T3, T5, W4 (Handy)
5. N2, dann nach Entscheidung E1: N3–N8 (Online)
6. W6 begleitend; Veröffentlichung der Seite erst nach eigener Freigabe

## 7. Entscheidungen für Mattis (mit Empfehlung)

| Nr. | Frage | Empfehlung |
| --- | --- | --- |
| 1 | Eigener kleiner Dienst für das Online-Finden im Browser (Cloudflare, Gratisstufe, Konto nötig, Datenschutzhinweis)? Ohne ihn kein Online im Browser. | ja |
| 2 | Browser und Windows-exe in einer Partie (exe bekommt eine Zusatzbibliothek, +4 MB)? | ja, das ist „volle Kompatibilität“ |
| 3 | Weiterleitung über den Dienst, wenn direkt nicht geht (Mobilfunk)? | ja |
| 4 | Darf ein Browser Gastgeber sein (hält an, wenn der Tab nicht vorn ist)? | ja, mit Hinweis |
| 5 | Wo liegt die Seite: GitHub Pages (kostenlos, sofort, aber nicht für Verkauf gedacht) oder itch.io (neues Konto)? | zum Testen GitHub Pages, für den Verkauf später itch.io |
| 6 | Hochformat: Hinweis „Gerät drehen“ statt eigenem Hochformat, auch am Tablet? | ja |
| 7 | Finger aufs Brett: erst markieren, zweites Tippen baut (nur Touch)? | ja |
| 8 | Am Handy alles größer, dafür weniger Platz fürs Brett? | ja |
| 9 | Zwei-Finger-Drehen zusätzlich zum Zoom? | ja |
| 10 | Einladungslink mit Code in der Adresse? | ja |
| 11 | „Karten nur beim Halten zeigen“ am Handy ausblenden? Schütteln zum Würfeln per Handy-Sensor weglassen? | beides ja |
| 12 | Test auf deinem eigenen Handy im WLAN (lokaler Server kurz im Heimnetz sichtbar, Windows fragt nach der Firewall)? | ja, vor W4/T3 |
| 13 | Ziel für den Umfang: erst Einzelspiel im Browser, dann Touch, dann Online (rund 30 Arbeitstage)? | ja, in dieser Reihenfolge |

## Bilder

- `web/web_menue.png` – Hauptmenü im Browser
- `web/qa/` – Partie im Browser (Bildfolge der ganzen Partie), `web/web_archipel.png` – Archipel
- `web/handy_quer_partie.png`, `web/handy_hoch_partie.png`, `web/tablet_quer_partie.png` – Partie in Handy quer (844×390), Handy hoch (390×844), Tablet quer
- `web/handy_quer_2_menue.png`, `web/handy_quer_3_lobby.png` – Neues Spiel und Lobby am Handy, per Tippen erreicht
- `web/gesten/uebersicht.png` – Ziehen, Spreizen, Drehen, Tippen auf „Zug beenden“
- `renderer/vergleich_spiel.png` – Windows-Renderer neben Web-Renderer
