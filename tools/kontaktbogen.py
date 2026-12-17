"""Kontaktbogen aus den Bildern von tools/ui_shots.gd: je Sprache und Größe ein Bogen mit allen Bildschirmen.

Aufruf: python tools/kontaktbogen.py <ordner> [<ausgabeordner>]
Erwartet Dateien <sprache>_<name>_<B>x<H>.png; schreibt kontakt_<sprache>_<B>x<H>.png.
"""
import re
import sys
from collections import defaultdict
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

THUMB_W = 480
COLS = 5
PAD = 12
LABEL_H = 26


def main() -> None:
    src = Path(sys.argv[1])
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else src
    out.mkdir(parents=True, exist_ok=True)
    groups = defaultdict(list)
    for f in sorted(src.glob("*.png")):
        m = re.match(r"^([a-z]{2})_(.+)_(\d+x\d+)\.png$", f.name)
        if m:
            groups[(m.group(1), m.group(3))].append((m.group(2), f))
    try:
        font = ImageFont.truetype("arial.ttf", 18)
    except OSError:
        font = ImageFont.load_default()
    for (lang, size), items in sorted(groups.items()):
        w, h = (int(v) for v in size.split("x"))
        th = round(THUMB_W * h / w)
        rows = (len(items) + COLS - 1) // COLS
        sheet = Image.new("RGB", (COLS * (THUMB_W + PAD) + PAD, rows * (th + LABEL_H + PAD) + PAD + 40), "#2a1f16")
        d = ImageDraw.Draw(sheet)
        d.text((PAD, 10), f"Inselvölker – {lang.upper()} {size} ({len(items)} Bildschirme)", fill="#f2ead6", font=font)
        for i, (name, f) in enumerate(items):
            x = PAD + (i % COLS) * (THUMB_W + PAD)
            y = 40 + PAD + (i // COLS) * (th + LABEL_H + PAD)
            img = Image.open(f).convert("RGB").resize((THUMB_W, th), Image.LANCZOS)
            sheet.paste(img, (x, y))
            d.text((x, y + th + 3), name, fill="#e8c872", font=font)
        target = out / f"kontakt_{lang}_{size}.png"
        sheet.save(target)
        print(target)


if __name__ == "__main__":
    main()
