"""Porträts der Völker (Higgsfield, von Mattis freigegeben: Reihe A aus hf_portraets_v2.png) für das Medaillon.

Liest entwuerfe/portraet_v2_A_<volk>.png (1024x1024, rundes Bild mit beigem Ring auf hellem Grund), findet den
äußeren Ring (erste scharfe Kante von außen je Seite), schneidet die Innenfläche ohne den gemalten Ring aus (den
Rahmen zeichnet das Medaillon in Volksfarbe) und speichert 256x256 als WebP nach assets/portraits/<volk-id>.webp.
Aufruf: python tools/make_portraits.py [Pfad zu entwuerfe]   (braucht Pillow)
"""
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT.parent / "entwuerfe"
DST = ROOT / "assets" / "portraits"
FILES = {"handelsliga": "handelsliga", "bergvolk": "bergvolk", "waldlaeufer": "waldlaeufer", "seefahrerbund": "seefahrer"}
INNER = 0.87  # Anteil des Außenradius: innerhalb des gemalten Rings
OUT = 256


def outer_edge(vals, thr=10):
    for i in range(3, len(vals)):
        if abs(vals[i] - vals[i - 3]) > thr:
            return i - 1
    return 0


DST.mkdir(parents=True, exist_ok=True)
for pid, name in FILES.items():
    im = Image.open(SRC / ("portraet_v2_A_%s.png" % name)).convert("RGB")
    g = im.convert("L")
    px = g.load()
    w, h = g.size
    band = range(h // 2 - 32, h // 2 + 33, 8)
    l = outer_edge([sum(px[x, y] for y in band) for x in range(w // 4)])
    r = outer_edge([sum(px[w - 1 - x, y] for y in band) for x in range(w // 4)])
    t = outer_edge([sum(px[x, y] for x in band) for y in range(h // 4)])
    b = outer_edge([sum(px[x, h - 1 - y] for x in band) for y in range(h // 4)])
    cx, cy = (l + w - 1 - r) / 2, (t + h - 1 - b) / 2
    rad = min(w - 1 - r - l, h - 1 - b - t) / 2 * INNER
    face = im.crop((int(cx - rad), int(cy - rad), int(cx + rad), int(cy + rad))).resize((OUT, OUT), Image.LANCZOS)
    face.save(DST / (pid + ".webp"), "WEBP", quality=90, method=6)
    print("geschrieben:", pid, "Mitte", (cx, cy), "Radius", round(rad))
