"""Zwei Bilder nebeneinander, Beschriftung in einem eigenen Streifen UNTER den Bildern (nie über dem Bild).
Aufruf: python tools/web_touch/nebeneinander.py links.png "Text links" rechts.png "Text rechts" aus.png [breite_je_bild]"""
import sys
from PIL import Image, ImageDraw, ImageFont
a, ta, b, tb, out = sys.argv[1:6]
w = int(sys.argv[6]) if len(sys.argv) > 6 else 0
ia, ib = Image.open(a).convert("RGB"), Image.open(b).convert("RGB")
if w:
    ia = ia.resize((w, round(ia.height * w / ia.width)), Image.LANCZOS)
    ib = ib.resize((w, round(ib.height * w / ib.width)), Image.LANCZOS)
h = max(ia.height, ib.height)
bar = 44
img = Image.new("RGB", (ia.width + ib.width + 8, h + bar), (30, 26, 20))
img.paste(ia, (0, 0)); img.paste(ib, (ia.width + 8, 0))
d = ImageDraw.Draw(img)
try:
    f = ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf", 24)
except OSError:
    f = ImageFont.load_default()
d.text((16, h + 6), ta, fill=(236, 214, 160), font=f)
d.text((ia.width + 24, h + 6), tb, fill=(236, 214, 160), font=f)
img.save(out)
