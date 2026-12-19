"""Setzt die Bilder aus tools/gebaeude_storyboard.tscn zu den drei Bildtafeln zusammen.

Aufruf: python tools/gebaeude_tafeln.py <ordner mit einzel/, umriss/, umriss_schraeg/, feld/>
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
BASE = Path(sys.argv[1])
WOOD = "#24170f"
PANEL = "#3b2718"
PARCH = "#f1e4c6"
MATT = "#cdb991"
GOLD = "#cfae62"
INK = "#1b120b"

NAMES = [
    ["Holzfällerlager I", "Holzfällerlager II", "Holzfällerlager III", "Sägewerk"],
    ["Lehmgrube I", "Lehmgrube II", "Lehmgrube III", "Ziegelei"],
    ["Schafstall I", "Schafstall II", "Schafstall III", "Weberei"],
    ["Mühle I", "Mühle II", "Mühle III", "Backhaus"],
    ["Mine I", "Mine II", "Mine III", "Steinmetz"],
    ["Dorf", "Hafen", "Handelsposten"],
]
KEYS = [[f"ertrag_{r}_1", f"ertrag_{r}_2", f"ertrag_{r}_3", f"werk_{r}"] for r in range(5)] + [["dorf", "hafen", "posten"]]


def font(size, title=False, bold=False):
    if title:
        return ImageFont.truetype(str(ROOT / "assets/fonts/InselTitel-Bold.ttf"), size)
    f = ImageFont.truetype(str(ROOT / "assets/fonts/Alegreya-Variable.ttf"), size)
    f.set_variation_by_name("Bold" if bold else "Medium")
    return f


def rounded(im, radius):
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, im.size[0] - 1, im.size[1] - 1], radius, fill=255)
    return mask


def center(d, xy, text, f, fill):
    w = d.textlength(text, font=f)
    d.text((xy[0] - w / 2, xy[1]), text, font=f, fill=fill)


def grid(title, sub, tile, cell, label_h=58):
    """tile(key, size) liefert das Bild einer Zelle."""
    tw, th = cell
    gap, pad, head = 22, 48, 150
    w = pad * 2 + tw * 4 + gap * 3 + 30
    h = head + 6 * (th + label_h + gap) + pad
    im = Image.new("RGB", (w, h), WOOD)
    d = ImageDraw.Draw(im)
    center(d, (w / 2, 34), title, font(66, True), PARCH)
    center(d, (w / 2, 106), sub, font(30), MATT)
    for r, row in enumerate(KEYS):
        y = head + r * (th + label_h + gap)
        x0 = pad if len(row) == 4 else (w - (tw * 3 + gap * 2)) // 2
        for c, key in enumerate(row):
            x = x0 + c * (tw + gap) + (30 if c == 3 else 0)
            d.rounded_rectangle([x - 5, y - 5, x + tw + 4, y + th + label_h], 16, fill=PANEL, outline="#8a6a3f", width=2)
            t = tile(key, (tw, th))
            im.paste(t, (x, y), rounded(t, 12))
            center(d, (x + tw / 2, y + th + 8), NAMES[r][c], font(32, bold=True), GOLD if c == 3 and len(row) == 4 else PARCH)
        if len(row) == 4:
            lx = pad + 3 * (tw + gap) + 3
            d.line([lx, y + 10, lx, y + th + label_h - 10], fill="#8a6a3f", width=2)
    return im


def tafel1():
    def tile(key, size):
        return Image.open(BASE / "einzel" / f"{key}.png").convert("RGB").resize(size, Image.LANCZOS)
    grid("Gebäude im Archipel", "Ertragsgebäude Stufe I bis III  ·  rechts die Werkstatt des Felds  ·  unten Dorf, Hafen, Handelsposten",
        tile, (448, 400)).save(BASE / "tafel1_gebaeude.png")


def tafel3():
    def tile(key, size):
        bg = Image.new("RGB", size, PARCH)
        big = Image.open(BASE / "umriss_schraeg" / f"{key}.png").convert("RGBA").resize(size, Image.LANCZOS)
        bg.paste(big, (0, 0), big)
        s = size[1] * 36 // 100
        small = Image.open(BASE / "umriss" / f"{key}.png").convert("RGBA").resize((s, s), Image.LANCZOS)
        d = ImageDraw.Draw(bg)
        d.rounded_rectangle([size[0] - s - 10, size[1] - s - 10, size[0] - 8, size[1] - 8], 10, fill="#e2d2ad")
        bg.paste(small, (size[0] - s - 9, size[1] - s - 9), small)
        return bg
    grid("Umrisse", "groß: schräg von vorn  ·  kleines Feld: aus Spielhöhe", tile, (448, 400)).save(BASE / "tafel3_umrisse.png")


def tafel2():
    neu = Image.open(BASE / "feld" / "neu_nah.png").convert("RGB")
    alt = Image.open(BASE / "feld" / "heute_nah.png").convert("RGB")
    neu_s = Image.open(BASE / "feld" / "neu.png").convert("RGB")
    alt_s = Image.open(BASE / "feld" / "heute.png").convert("RGB")
    bw, bh = 1180, int(1180 * neu.size[1] / neu.size[0])
    sw, sh = neu_s.size[0] // 2, neu_s.size[1] // 2
    pad, gap, head = 48, 36, 150
    w = pad * 2 + bw * 2 + gap
    h = head + bh + 70 + sh + 70 + pad
    im = Image.new("RGB", (w, h), WOOD)
    d = ImageDraw.Draw(im)
    center(d, (w / 2, 34), "Auf dem Feld", font(66, True), PARCH)
    center(d, (w / 2, 106), "zwei Volksfarben  ·  je Feld Ertrag I, II, III und die Werkstatt", font(30), MATT)
    for i, (big, small, name) in enumerate([(neu, neu_s, "Neu"), (alt, alt_s, "Heute")]):
        x = pad + i * (bw + gap)
        t = big.resize((bw, bh), Image.LANCZOS)
        im.paste(t, (x, head), rounded(t, 14))
        center(d, (x + bw / 2, head + bh + 10), name, font(40, bold=True), GOLD if i == 0 else PARCH)
        y2 = head + bh + 70
        t2 = small.resize((sw, sh), Image.LANCZOS)
        im.paste(t2, (x + (bw - sw) // 2, y2), rounded(t2, 12))
        center(d, (x + bw / 2, y2 + sh + 10), name + " in Spielgröße", font(30), MATT)
    im.save(BASE / "tafel2_auf_dem_feld.png")


tafel1()
tafel2()
tafel3()
for n in ["tafel1_gebaeude", "tafel2_auf_dem_feld", "tafel3_umrisse"]:
    im = Image.open(BASE / f"{n}.png")
    im.resize((im.size[0] // 4, im.size[1] // 4), Image.LANCZOS).save(BASE / f"{n}_3m.png")
print("Tafeln fertig")
