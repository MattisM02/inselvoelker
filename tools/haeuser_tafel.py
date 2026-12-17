"""Setzt die Aufnahmen aus tools/haeuser_storyboard.tscn zur Tafel zusammen (heute / A / B, nah, Brett, Farbsehschwäche).
Aufruf: python tools/haeuser_tafel.py <aufnahme-ordner> <ziel.png>"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1].rstrip("/") + "/", sys.argv[2]
WOOD_D, WOOD, EDGE, PARCH, MATT, GOLD = "#24170f", "#3b2718", "#8a6a3f", "#f1e4c6", "#cdb991", "#cfae62"
V = [("heute", "Heute", "alles in Volksfarbe"),
     ("a", "Vorschlag A", "gleiche Modelle, neu bemalt"),
     ("b", "Vorschlag B", "neue Modelle (Vorschau als Rohform)")]
P = [("handelsliga", "Handelsliga"), ("bergvolk", "Bergvolk"), ("waldlaeufer", "Waldläufer"), ("seefahrerbund", "Seefahrerbund")]
# Machado u. a. 2009, volle Ausprägung, im linearen RGB
CVD = [("Rotblind", [[.152286, 1.052583, -.204868], [.114503, .786281, .099216], [-.003882, -.048116, 1.051998]]),
       ("Grünblind", [[.367322, .860646, -.227968], [.280085, .672501, .047413], [-.01182, .04294, .968881]]),
       ("Blaublind", [[1.255528, -.076749, -.178779], [-.078411, .930809, .147602], [.004733, .691367, .3039]]),
       ("Graustufen", [[.2126, .7152, .0722]] * 3)]


def font(size, title=False):
    f = ImageFont.truetype("assets/fonts/" + ("CinzelDecorative-Bold.ttf" if title else "Alegreya-Variable.ttf"), size)
    if not title:
        f.set_variation_by_axes([700])
    return f


def lin(a):
    a = np.asarray(a, np.float64) / 255
    return np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4)


def cvd(a, m):
    l = np.clip(lin(a) @ np.array(m).T, 0, 1)
    return (np.where(l <= .0031308, l * 12.92, 1.055 * l ** (1 / 2.4) - .055) * 255).round().astype(np.uint8)


def lab(rgb):
    x = lin(rgb) @ np.array([[.4124, .3576, .1805], [.2126, .7152, .0722], [.0193, .1192, .9505]]).T / [.9505, 1, 1.089]
    f = np.where(x > .008856, np.cbrt(x), 7.787 * x + 16 / 116)
    return np.array([116 * f[1] - 16, 500 * (f[0] - f[1]), 200 * (f[1] - f[2])])


def crop(name, box, size):
    im = Image.open(SRC + name + ".png").convert("RGB")
    w, h = im.size
    return im.crop([int(box[0] * w), int(box[1] * h), int(box[2] * w), int(box[3] * h)]).resize(size, Image.LANCZOS)


CW, GAP, LEFT, TOP = 760, 24, 100, 250
NH, BH = 365, 623
SW = (CW - 12) // 2
SH = 300
y_board = TOP + 4 * (NH + 12) + 70
y_cvd = y_board + BH + 76
H = y_cvd + 2 * (SH + 12) + 130
W = LEFT + 3 * CW + 2 * GAP + 40
img = Image.new("RGB", (W, H), WOOD_D)
d = ImageDraw.Draw(img)


def text(x, y, s, size, col=PARCH, title=False, anchor="la"):
    d.text((x, y), s, font=font(size, title), fill=col, anchor=anchor)


def paste(im, x, y, edge=EDGE):
    d.rounded_rectangle([x - 4, y - 4, x + im.width + 3, y + im.height + 3], 8, fill=edge)
    img.paste(im, (x, y))


def side(y0, h, s):
    t = Image.new("RGB", (h, 60), WOOD_D)
    ImageDraw.Draw(t).text((h // 2, 30), s, font=font(32), fill=GOLD, anchor="mm")
    img.paste(t.rotate(90, expand=True), (22, y0))


text(W // 2, 22, "Häuser und Straßen", 58, PARCH, True, "ma")
for c, (v, t1, t2) in enumerate(V):
    x = LEFT + c * (CW + GAP)
    d.rounded_rectangle([x - 4, 112, x + CW + 3, 200], 10, fill=WOOD, outline=GOLD if c else EDGE, width=3)
    text(x + CW // 2, 116, t1, 42, GOLD if c else PARCH, anchor="ma")
    text(x + CW // 2, 163, t2, 27, MATT, anchor="ma")
    for fx, s in [(.135, "Siedlung"), (.475, "Stadt"), (.85, "Straße")]:
        text(x + int(fx * CW), 210, s, 27, PARCH, anchor="ma")
    for r, (p, _) in enumerate(P):
        paste(crop(f"nah_{v}_{p}", (.193, .15, .813, .68), (CW, NH)), x, TOP + r * (NH + 12))
    paste(crop("brett_" + v, (450 / 1920, 60 / 1080, 1450 / 1920, 880 / 1080), (CW, BH)), x, y_board)
    small = np.asarray(crop("brett_" + v, (545 / 1920, 145 / 1080, 1365 / 1920, 803 / 1080), (SW, SH)))
    for k, (n, m) in enumerate(CVD):
        sx, sy = x + (k % 2) * (SW + 12), y_cvd + (k // 2) * (SH + 12)
        paste(Image.fromarray(cvd(small, m)), sx, sy)
        d.rounded_rectangle([sx + 6, sy + 6, sx + 148, sy + 42], 6, fill=WOOD)
        text(sx + 77, sy + 23, n, 25, PARCH, anchor="mm")
for r, (_, n) in enumerate(P):
    side(TOP + r * (NH + 12), NH, n)
text(LEFT, y_board - 54, "Auf dem ganzen Brett, wie im Spiel", 34, GOLD)
text(LEFT, y_cvd - 54, "So sehen es Spieler mit Farbsehschwäche", 34, GOLD)
side(y_board, BH, "Spielansicht")
side(y_cvd, 2 * SH + 12, "Farbsehschwäche")
yf = y_cvd + 2 * (SH + 12) + 12
for c, (a, b) in enumerate([("Kosten: –", "bleibt, wie es ist"),
                            ("Kosten: 0 Credits", "Stadt so hoch wie heute"),
                            ("Kosten: ca. 120 Credits", "12 Bilder je 1 + 12 Modelle (Tripo H3.1) je 9")]):
    x = LEFT + c * (CW + GAP) + CW // 2
    text(x, yf, a, 36, GOLD if c else PARCH, anchor="ma")
    text(x, yf + 46, b, 27, MATT, anchor="ma")
img.save(OUT)
print("Tafel", img.size)

# Messung: kleinster Farbabstand (CIE76) zwischen den Dächern der vier Völker (Siedlung, Nahaufnahme).
SPOT = {"heute": [(165, 140), (135, 550), (150, 910), (110, 1310)], "b": [(165, 160), (130, 555), (160, 905), (130, 1300)]}
for v, _, _ in V:
    cols = []
    for r, (p, _) in enumerate(P):
        a = np.asarray(Image.open(SRC + f"nah_{v}_{p}.png").convert("RGB"))
        u, w = SPOT.get(v, SPOT["heute"])[r]
        px, py = int((.1 + .8 * u / 645) * a.shape[1]), int((.2 + .6 * (w - 375 * r) / 370) * a.shape[0])
        cols.append(np.median(a[py - 10:py + 10, px - 10:px + 10].reshape(-1, 3), 0))
    res = []
    for n, m in [("normal", np.eye(3))] + CVD:
        L = [lab(cvd(c, m)) for c in cols]
        res.append("%s %.0f" % (n, min(np.linalg.norm(L[i] - L[j]) for i in range(4) for j in range(i))))
    print(v, [tuple(int(q) for q in c) for c in cols], res)
