# Porträts der Völker

Herkunft: mit Higgsfield erzeugt (Modell GPT Image 2.6, Storyboard Porträts v2 vom 16.12.2026, Kosten im
`assets/credits_log.csv`). Mattis hat am 16.12. die obere Reihe „A“ aus `entwuerfe/hf_portraets_v2.png` freigegeben.
Die Rechte liegen beim Projekt Inselvölker; es gelten die Nutzungsbedingungen von Higgsfield für erzeugte Bilder.

Quellen sind die Einzelbilder `entwuerfe/portraet_v2_A_<volk>.png` (1024x1024, nicht im Repo). `tools/make_portraits.py`
schneidet die Innenfläche ohne den gemalten Ring aus und speichert sie als `<volk-id>.webp` in 256x256. Den Rahmen in
Volksfarbe zeichnet das Medaillon (`scripts/ui/medallion.gd`).

| Datei | Quelle |
| --- | --- |
| `handelsliga.webp` | `portraet_v2_A_handelsliga.png` |
| `bergvolk.webp` | `portraet_v2_A_bergvolk.png` |
| `waldlaeufer.webp` | `portraet_v2_A_waldlaeufer.png` |
| `seefahrerbund.webp` | `portraet_v2_A_seefahrer.png` |
