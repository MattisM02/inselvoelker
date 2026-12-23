"""Low-Poly-Kartenbilder (Higgsfield, von Mattis freigegeben) für das Spiel aufbereiten.

Liest entwuerfe/lowpoly_*.png (896x1120, Karte auf hellem Grund), sucht den Kartenrand (erste scharfe Kante von
außen entlang der Mittellinien; der weiche Schatten zählt nicht), schneidet zu, stellt die runden Ecken frei und
speichert einheitlich 240x332 als WebP nach assets/cards/. Für die Münzen zusätzlich das runde Symbol samt Ring
der Rohstoffkarten (coin_*.webp, 128x128, außen frei).
Aufruf: python tools/make_cards.py [Pfad zu entwuerfe]   (braucht Pillow)
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SRC = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT.parent / "entwuerfe"
DST = ROOT / "assets" / "cards"
SIZE = (240, 332)
COIN = 128
CARDS = {
    "res_wood": "lowpoly_r_holz", "res_brick": "lowpoly_r_lehm", "res_wool": "lowpoly_r_wolle",
    "res_grain": "lowpoly_r_getreide", "res_ore": "lowpoly_r_erz",
    "dev_guard": "lowpoly_e_waechter", "dev_road_building": "lowpoly_e_wegebau", "dev_discovery": "lowpoly_e_fund",
    "dev_monopoly": "lowpoly_e_monopol", "dev_victory_point": "lowpoly_siegpunkt", "back": "lowpoly_rueckseite",
}


def first_edge(vals, thr=6):
    for i in range(2, len(vals)):
        if abs(vals[i] - vals[i - 2]) > thr:
            return i - 1
    return 0


def card_box(im):
    g = im.convert("L")
    w, h = g.size
    px = g.load()
    row = [sum(px[x, yy] for yy in range(h // 2 - 20, h // 2 + 21, 10)) / 5 for x in range(w)]
    col = [sum(px[xx, y] for xx in range(w // 2 - 20, w // 2 + 21, 10)) / 5 for y in range(h)]
    inset = 4  # Saum aus Hintergrund und Schatten weglassen
    return (first_edge(row) + inset, first_edge(col) + inset,
            w - 1 - first_edge(row[::-1]) - inset, h - 1 - first_edge(col[::-1]) - inset)


def rounded_mask(size, radius, scale=4):
    big = Image.new("L", (size[0] * scale, size[1] * scale), 0)
    ImageDraw.Draw(big).rounded_rectangle((0, 0, big.width - 1, big.height - 1), radius * scale, fill=255)
    return big.resize(size, Image.LANCZOS)


def circle_mask(d, scale=4):
    big = Image.new("L", (d * scale, d * scale), 0)
    ImageDraw.Draw(big).ellipse((0, 0, big.width - 1, big.height - 1), fill=255)
    return big.resize((d, d), Image.LANCZOS)


def ring_box(card):
    """Ring der Rohstoffkarte: helle, kaum gesättigte Pixel im mittleren Bereich der (zugeschnittenen) Karte."""
    w, h = card.size
    hsv = card.convert("HSV").load()
    xs, ys = [], []
    for y in range(int(h * 0.18), int(h * 0.86)):
        for x in range(int(w * 0.08), int(w * 0.92)):
            hh, s, v = hsv[x, y]
            if v > 205 and s < 70:
                xs.append(x)
                ys.append(y)
    xs.sort()
    ys.sort()
    k = len(xs) // 200  # Ausreißer (Glanzlichter) an den Enden weglassen
    return xs[k], ys[k], xs[-1 - k], ys[-1 - k]


DST.mkdir(parents=True, exist_ok=True)
for out, name in CARDS.items():
    if out.startswith("res_"):
        continue  # Rohstoffe: überall die gestochene Münze (Res.icon), keine Kartenbilder und Münzen mehr
    im = Image.open(SRC / (name + ".png")).convert("RGB")
    card = im.crop(card_box(im)).resize(SIZE, Image.LANCZOS)
    card.putalpha(rounded_mask(SIZE, 16))
    card.save(DST / (out + ".webp"), "WEBP", quality=88, method=6)
    if out.startswith("res_"):
        x0, y0, x1, y1 = ring_box(card.convert("RGB"))
        cx, cy, r = (x0 + x1) / 2, (y0 + y1) / 2, max(x1 - x0, y1 - y0) / 2 + 1
        coin = card.convert("RGB").crop((int(cx - r), int(cy - r), int(cx + r), int(cy + r))).resize((COIN, COIN), Image.LANCZOS)
        coin.putalpha(circle_mask(COIN))
        coin.save(DST / ("coin_" + out[4:] + ".webp"), "WEBP", quality=90, method=6)
    print("geschrieben:", out)
