# Kartenbilder

Herkunft: mit Higgsfield erzeugt (Modell GPT Image 2.6, Low-Poly-Kartensatz vom 16.12.2026, Kosten im
`assets/credits_log.csv` unter `lowpoly_karte_*`). Mattis hat die Bilder am 16.12. freigegeben.
Die Rechte liegen beim Projekt Inselvölker; es gelten die Nutzungsbedingungen von Higgsfield für erzeugte Bilder.

Quellen sind die Einzelbilder `entwuerfe/lowpoly_*.png` (896x1120, nicht im Repo). `tools/make_cards.py` macht daraus:
- Zuschnitt auf den Kartenrand, runde Ecken frei, 240x332, WebP.

Rohstoffkarten und Münzen (`res_*.webp`, `coin_*.webp`) gibt es seit dem 23.12.2026 nicht mehr: Rohstoffe zeigen
überall die gestochene Münze des Kartentischs (`Res.icon`, `assets/icons/res_*.svg` aus `KtArt.COINS`), auch im Flug.

| Datei | Quelle | Einsatz |
| --- | --- | --- |
| `dev_guard/road_building/discovery/monopoly.webp` | `lowpoly_e_waechter/wegebau/fund/monopol.png` | Entwicklungskarten |
| `dev_victory_point.webp` | `lowpoly_siegpunkt.png` | Siegpunktkarte |
| `back.webp` | `lowpoly_rueckseite.png` | Rückseite (verdeckte Karten, Kartenzahl auf der Tafel mit Rand in Volksfarbe) |
