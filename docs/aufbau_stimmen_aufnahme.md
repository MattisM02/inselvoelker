# Stimmen-Aufnahmeliste für Aufbau NEU

Diese Liste ist für **Mattis und seine Freunde**. Die menschlichen Laute der Dorfbewohner und Wächter nehmt **ihr selbst** auf –
das klingt echter als alles, was ein Computer erzeugt. Alle anderen Geräusche (Axt, Hammer, Schritte, Wind, Vögel …) macht das
Spiel selbst; dafür müsst ihr nichts aufnehmen.

## So geht's (fünf Minuten Anleitung)

1. **Handy reicht.** Sprachmemo-App oder Diktiergerät, ruhiger Raum (Teppich, Vorhänge oder Kleiderschrank helfen gegen Hall).
   Das Handy etwa eine Handbreit vom Mund halten, leicht seitlich, damit es nicht „plopp“ macht.
2. **Pro Eintrag 2–3 Varianten** aufnehmen (steht in der Spalte „Varianten“). Jede Variante ein bisschen anders sprechen –
   anderer Ton, andere Betonung. Das Spiel wählt zufällig, damit es nicht jedes Mal gleich klingt.
3. **Vorschläge sind nur Vorschläge.** „Hm?“ oder „Hejo!“ sind Fantasiesilben; ihr dürft auch echte Wörter nehmen oder etwas
   ganz Eigenes. Wichtig ist die **Stimmung**. Nach jedem Satz kurz Stille lassen, nicht mitten im Wort abschneiden.
4. **Pro Volk eine andere Stimme oder Färbung:** Bergvolk tief und knapp, Handelsliga freundlich und flink, Waldläufer leise und
   hell, Seefahrerbund rau und laut. Ein Sprecher darf mehrere Völker machen, wenn er die Stimme verstellt.
5. **Speichern als WAV oder OGG** (jede Sprachmemo-App kann exportieren; `.m4a` vorher mit einem Online-Umwandler in WAV
   oder OGG wandeln). Jede Aufnahme ist **eine eigene Datei**, nur das Gesprochene, ohne Pause davor oder danach.
6. **Dateiname genau wie in der Liste** (Kleinbuchstaben, Unterstriche, die Nummer am Ende), und in den **Ordner des Volkes**
   legen. Ist ein Name falsch, hört das Spiel die Datei einfach nicht – dann bleibt der leise Platzhalter.
7. **Bescheid sagen**, wenn Dateien liegen: Das Spiel nimmt sie beim nächsten Start von selbst (Godot muss sie einmal einlesen –
   das erledigt der Koordinator).

**Empfohlene Reihenfolge:** zuerst **nur ein Volk als Probe** (das Bergvolk: B1, B2, W1 = 9 Dateien). Anhören, ob es passt,
dann erst die anderen drei Völker.

## Wohin mit den Dateien

Alle Stimmen liegen im Projekt unter `assets/sounds/aufbau/stimmen/<volk>/`:

| Ordner | Volk |
| --- | --- |
| `assets/sounds/aufbau/stimmen/bergvolk/` | Bergvolk |
| `assets/sounds/aufbau/stimmen/handelsliga/` | Handelsliga |
| `assets/sounds/aufbau/stimmen/waldlaeufer/` | Waldläufer |
| `assets/sounds/aufbau/stimmen/seefahrerbund/` | Seefahrerbund |

**Namensregel:** `<ereignis>_<nummer>.ogg` (oder `.wav`), Nummer ab 1, bis zu 4 Varianten. Das Volk steckt im Ordner, nicht im Namen.
Beispiel: `assets/sounds/aufbau/stimmen/bergvolk/bewohner_gewaehlt_2.ogg`. Liegt nur eine Datei ohne Nummer
(`bewohner_gewaehlt.ogg`), nimmt das Spiel auch die. Spielt eine Stimme, hört man zusätzlich das passende Geräusch
(z. B. Klirren beim Wächter) aus dem Code – das gehört nicht in die Aufnahme.

## Die Einträge


## Rolle: Bewohner


### Bewohner – Bergvolk

Stimme: tief, knapp, ein wenig brummig – wie jemand, der nicht viel redet, aber verlässlich ist.

| Nr | Wann im Spiel | Was man sagt oder macht (Vorschlag) | Stimmung | Länge | Varianten | Datei (Ordner + Name) |
| --- | --- | --- | --- | --- | --- | --- |
| B1 | Man klickt einen Bewohner an | „Hm?“ | fragend, wach | 0,4–0,7 s | 3 | `assets/sounds/aufbau/stimmen/bergvolk/bewohner_gewaehlt_1.ogg` (und `_2`, `_3`) |
| B2 | Der Bewohner bekommt einen Auftrag und geht los | „Mh. Gut.“ | zustimmend, tatkräftig | 0,5–0,8 s | 3 | `assets/sounds/aufbau/stimmen/bergvolk/befehl_bestaetigt_1.ogg` (und `_2`, `_3`) |
| B3 | Der Bewohner wird von der Arbeit zurückgerufen | „Pah.“ | kurz, gelassen, ein wenig enttäuscht | 0,3–0,5 s | 2 | `assets/sounds/aufbau/stimmen/bergvolk/befehl_zurueck_1.ogg` (und `_2`) |
| B4 | Ein neuer Bewohner ist im Dorf angekommen | „Hoh!“ | fröhlich, grüßend | 0,8–1,2 s | 2 | `assets/sounds/aufbau/stimmen/bergvolk/ausbildung_fertig_bewohner_1.ogg` (und `_2`) |

### Bewohner – Handelsliga

Stimme: freundlich, flink, ein bisschen aufgeweckt – wie jemand, der gleich etwas Gutes vorhat.

| Nr | Wann im Spiel | Was man sagt oder macht (Vorschlag) | Stimmung | Länge | Varianten | Datei (Ordner + Name) |
| --- | --- | --- | --- | --- | --- | --- |
| B1 | Man klickt einen Bewohner an | „Ja?“ | fragend, wach | 0,4–0,7 s | 3 | `assets/sounds/aufbau/stimmen/handelsliga/bewohner_gewaehlt_1.ogg` (und `_2`, `_3`) |
| B2 | Der Bewohner bekommt einen Auftrag und geht los | „Wird gemacht!“ | zustimmend, tatkräftig | 0,5–0,8 s | 3 | `assets/sounds/aufbau/stimmen/handelsliga/befehl_bestaetigt_1.ogg` (und `_2`, `_3`) |
| B3 | Der Bewohner wird von der Arbeit zurückgerufen | „Oh, na gut.“ | kurz, gelassen, ein wenig enttäuscht | 0,3–0,5 s | 2 | `assets/sounds/aufbau/stimmen/handelsliga/befehl_zurueck_1.ogg` (und `_2`) |
| B4 | Ein neuer Bewohner ist im Dorf angekommen | „Hejo!“ | fröhlich, grüßend | 0,8–1,2 s | 2 | `assets/sounds/aufbau/stimmen/handelsliga/ausbildung_fertig_bewohner_1.ogg` (und `_2`) |

### Bewohner – Waldläufer

Stimme: leise, hell, fast gehaucht – wie jemand, der im Wald niemanden aufschrecken will.

| Nr | Wann im Spiel | Was man sagt oder macht (Vorschlag) | Stimmung | Länge | Varianten | Datei (Ordner + Name) |
| --- | --- | --- | --- | --- | --- | --- |
| B1 | Man klickt einen Bewohner an | „Hm?“ | fragend, wach | 0,4–0,7 s | 3 | `assets/sounds/aufbau/stimmen/waldlaeufer/bewohner_gewaehlt_1.ogg` (und `_2`, `_3`) |
| B2 | Der Bewohner bekommt einen Auftrag und geht los | „Mh-hm.“ | zustimmend, tatkräftig | 0,5–0,8 s | 3 | `assets/sounds/aufbau/stimmen/waldlaeufer/befehl_bestaetigt_1.ogg` (und `_2`, `_3`) |
| B3 | Der Bewohner wird von der Arbeit zurückgerufen | „Oh.“ | kurz, gelassen, ein wenig enttäuscht | 0,3–0,5 s | 2 | `assets/sounds/aufbau/stimmen/waldlaeufer/befehl_zurueck_1.ogg` (und `_2`) |
| B4 | Ein neuer Bewohner ist im Dorf angekommen | „Hejo …“ | fröhlich, grüßend | 0,8–1,2 s | 2 | `assets/sounds/aufbau/stimmen/waldlaeufer/ausbildung_fertig_bewohner_1.ogg` (und `_2`) |

### Bewohner – Seefahrerbund

Stimme: rau, laut, derb – wie jemand, der gegen den Wind ruft.

| Nr | Wann im Spiel | Was man sagt oder macht (Vorschlag) | Stimmung | Länge | Varianten | Datei (Ordner + Name) |
| --- | --- | --- | --- | --- | --- | --- |
| B1 | Man klickt einen Bewohner an | „Hä?“ | fragend, wach | 0,4–0,7 s | 3 | `assets/sounds/aufbau/stimmen/seefahrerbund/bewohner_gewaehlt_1.ogg` (und `_2`, `_3`) |
| B2 | Der Bewohner bekommt einen Auftrag und geht los | „Aye, mach ich!“ | zustimmend, tatkräftig | 0,5–0,8 s | 3 | `assets/sounds/aufbau/stimmen/seefahrerbund/befehl_bestaetigt_1.ogg` (und `_2`, `_3`) |
| B3 | Der Bewohner wird von der Arbeit zurückgerufen | „Tse!“ | kurz, gelassen, ein wenig enttäuscht | 0,3–0,5 s | 2 | `assets/sounds/aufbau/stimmen/seefahrerbund/befehl_zurueck_1.ogg` (und `_2`) |
| B4 | Ein neuer Bewohner ist im Dorf angekommen | „Hejooo!“ | fröhlich, grüßend | 0,8–1,2 s | 2 | `assets/sounds/aufbau/stimmen/seefahrerbund/ausbildung_fertig_bewohner_1.ogg` (und `_2`) |

## Rolle: Wächter


### Wächter – Bergvolk

Stimme: tief, knapp, ein wenig brummig – wie jemand, der nicht viel redet, aber verlässlich ist.

| Nr | Wann im Spiel | Was man sagt oder macht (Vorschlag) | Stimmung | Länge | Varianten | Datei (Ordner + Name) |
| --- | --- | --- | --- | --- | --- | --- |
| W1 | Man klickt einen Wächter an | „Ha.“ | fest, knapp, Haltung | 0,5–0,8 s | 3 | `assets/sounds/aufbau/stimmen/bergvolk/einheit_gewaehlt_1.ogg` (und `_2`, `_3`) |
| W2 | Ein Bewohner wird zum Wächter ausgebildet (Beginn) | „Hm. Gut.“ | entschlossen | 0,4–0,7 s | 2 | `assets/sounds/aufbau/stimmen/bergvolk/ausbildung_start_waechter_1.ogg` (und `_2`) |
| W3 | Der Wächter ist fertig ausgebildet | „Bereit.“ | stolz, kräftig | 0,8–1,2 s | 2 | `assets/sounds/aufbau/stimmen/bergvolk/ausbildung_fertig_waechter_1.ogg` (und `_2`) |
| W4 | Der Sammelpunkt (Banner) wird gesetzt | „Hier!“ | rufend, einladend | 0,6–1,0 s | 2 | `assets/sounds/aufbau/stimmen/bergvolk/banner_gesetzt_1.ogg` (und `_2`) |

### Wächter – Handelsliga

Stimme: freundlich, flink, ein bisschen aufgeweckt – wie jemand, der gleich etwas Gutes vorhat.

| Nr | Wann im Spiel | Was man sagt oder macht (Vorschlag) | Stimmung | Länge | Varianten | Datei (Ordner + Name) |
| --- | --- | --- | --- | --- | --- | --- |
| W1 | Man klickt einen Wächter an | „Ha, bitte!“ | fest, knapp, Haltung | 0,5–0,8 s | 3 | `assets/sounds/aufbau/stimmen/handelsliga/einheit_gewaehlt_1.ogg` (und `_2`, `_3`) |
| W2 | Ein Bewohner wird zum Wächter ausgebildet (Beginn) | „Aha, los!“ | entschlossen | 0,4–0,7 s | 2 | `assets/sounds/aufbau/stimmen/handelsliga/ausbildung_start_waechter_1.ogg` (und `_2`) |
| W3 | Der Wächter ist fertig ausgebildet | „Bereit, bitte sehr!“ | stolz, kräftig | 0,8–1,2 s | 2 | `assets/sounds/aufbau/stimmen/handelsliga/ausbildung_fertig_waechter_1.ogg` (und `_2`) |
| W4 | Der Sammelpunkt (Banner) wird gesetzt | „Hierher!“ | rufend, einladend | 0,6–1,0 s | 2 | `assets/sounds/aufbau/stimmen/handelsliga/banner_gesetzt_1.ogg` (und `_2`) |

### Wächter – Waldläufer

Stimme: leise, hell, fast gehaucht – wie jemand, der im Wald niemanden aufschrecken will.

| Nr | Wann im Spiel | Was man sagt oder macht (Vorschlag) | Stimmung | Länge | Varianten | Datei (Ordner + Name) |
| --- | --- | --- | --- | --- | --- | --- |
| W1 | Man klickt einen Wächter an | „Ha!“ | fest, knapp, Haltung | 0,5–0,8 s | 3 | `assets/sounds/aufbau/stimmen/waldlaeufer/einheit_gewaehlt_1.ogg` (und `_2`, `_3`) |
| W2 | Ein Bewohner wird zum Wächter ausgebildet (Beginn) | „Ah, ja.“ | entschlossen | 0,4–0,7 s | 2 | `assets/sounds/aufbau/stimmen/waldlaeufer/ausbildung_start_waechter_1.ogg` (und `_2`) |
| W3 | Der Wächter ist fertig ausgebildet | „Bereit.“ | stolz, kräftig | 0,8–1,2 s | 2 | `assets/sounds/aufbau/stimmen/waldlaeufer/ausbildung_fertig_waechter_1.ogg` (und `_2`) |
| W4 | Der Sammelpunkt (Banner) wird gesetzt | „Hier entlang.“ | rufend, einladend | 0,6–1,0 s | 2 | `assets/sounds/aufbau/stimmen/waldlaeufer/banner_gesetzt_1.ogg` (und `_2`) |

### Wächter – Seefahrerbund

Stimme: rau, laut, derb – wie jemand, der gegen den Wind ruft.

| Nr | Wann im Spiel | Was man sagt oder macht (Vorschlag) | Stimmung | Länge | Varianten | Datei (Ordner + Name) |
| --- | --- | --- | --- | --- | --- | --- |
| W1 | Man klickt einen Wächter an | „Ha! Zu Befehl!“ | fest, knapp, Haltung | 0,5–0,8 s | 3 | `assets/sounds/aufbau/stimmen/seefahrerbund/einheit_gewaehlt_1.ogg` (und `_2`, `_3`) |
| W2 | Ein Bewohner wird zum Wächter ausgebildet (Beginn) | „Los jetzt!“ | entschlossen | 0,4–0,7 s | 2 | `assets/sounds/aufbau/stimmen/seefahrerbund/ausbildung_start_waechter_1.ogg` (und `_2`) |
| W3 | Der Wächter ist fertig ausgebildet | „Klar zum Dienst!“ | stolz, kräftig | 0,8–1,2 s | 2 | `assets/sounds/aufbau/stimmen/seefahrerbund/ausbildung_fertig_waechter_1.ogg` (und `_2`) |
| W4 | Der Sammelpunkt (Banner) wird gesetzt | „Alle her!“ | rufend, einladend | 0,6–1,0 s | 2 | `assets/sounds/aufbau/stimmen/seefahrerbund/banner_gesetzt_1.ogg` (und `_2`) |


## Zählung

Je Volk 19 Dateien (Bewohner 10, Wächter 9), bei vier Völkern **76 Aufnahmen**. Die Probe mit einem Volk ist B1, B2 und W1
(9 Dateien).

## Was bewusst nicht in dieser Liste steht

Das Spiel macht diese Geräusche selbst aus dem Code, mit je Volk anderem Klang (Werkzeuge und Gebäude nach Baustil): Axt, Spitzhacke,
Spaten, Sichel, Schere, Hammer, Amboss, Schritte, fallender Baum, Tor, Markt, Schaf, Donner, Horn, Glocke, außerdem Wind, Vögel,
Grillen, Regen und der Falkenruf. Wer möchte, kann einzelne davon später **selbst aufnehmen** (echte Axt, echte Glocke) – das ist ein
Bonus, kein Muss; solche Dateien kämen dann nach `assets/sounds/aufbau/geraeusche/` (Näheres in `docs/aufbau_toene.md`).
