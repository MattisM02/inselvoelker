"""Vergleichsbogen Klassisch | Archipel: je Lage eine Zeile mit beiden Bildern und den Unterschieden.
Aufruf: python tools/einheit_vergleich.py <ordner> <ausgabe.png> <zeilen.txt>
zeilen.txt: je Zeile  Lage | Bild klassisch | Bild Archipel | Unterschied 1; Unterschied 2 …  (Pfade relativ zum Ordner,
"-" = kein Bild)."""
import sys, textwrap
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

root, out, rows_file = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
W, H, TEXT_W, PAD, HEAD = 560, 315, 430, 10, 44


def font(px, bold=False):
    for name in (["arialbd.ttf"] if bold else []) + ["arial.ttf", "DejaVuSans.ttf"]:
        try:
            return ImageFont.truetype(name, px)
        except OSError:
            pass
    return ImageFont.load_default()


rows = [[c.strip() for c in l.split("|")] for l in Path(rows_file).read_text(encoding="utf-8").splitlines() if l.strip() and not l.startswith("#")]
sheet = Image.new("RGB", (PAD * 4 + W * 2 + TEXT_W, HEAD + len(rows) * (H + PAD) + PAD), "#24170f")
d = ImageDraw.Draw(sheet)
for i, t in enumerate(["Klassisch", "Archipel", "Unterschiede"]):
    d.text((PAD + i * (W + PAD) + 4, 10), t, font=font(22, True), fill="#cfae62")
for r, (name, a, b, notes) in enumerate(rows):
    y = HEAD + r * (H + PAD)
    for i, f in enumerate([a, b]):
        x = PAD + i * (W + PAD)
        if f != "-" and (root / f).exists():
            sheet.paste(Image.open(root / f).convert("RGB").resize((W, H), Image.LANCZOS), (x, y))
        else:
            d.rectangle([x, y, x + W, y + H], fill="#3b2718")
            d.text((x + 20, y + H // 2 - 10), "gibt es nicht" if f == "-" else "fehlt: " + f, font=font(18), fill="#cdb991")
    x = PAD * 3 + W * 2
    d.text((x, y), name, font=font(20, True), fill="#f1e4c6")
    ty = y + 30
    for n in [n.strip() for n in notes.split(";") if n.strip()]:
        for k, line in enumerate(textwrap.wrap(n, 52)):
            d.text((x + (0 if k == 0 else 12), ty), ("• " if k == 0 else "") + line, font=font(14), fill="#cdb991")
            ty += 18
        ty += 3
sheet.save(out)
print(out, sheet.size)
