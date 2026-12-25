"""Vergleichsbogen für Grafik Runde 2: zwei Bilder nebeneinander, Beschriftung als Streifen UNTER dem Bild.

python tools/aufbau_grafik2_bogen.py <vorher.png> <nachher.png> <ziel.png> "Titel" [--links="vorher"] [--rechts="nachher"]
Nichts liegt über dem Spielbild: „vorher“ und „nachher“ stehen im Streifen unter der jeweiligen Hälfte.
"""
import sys
from PIL import Image, ImageDraw, ImageFont

SCHRIFT = "assets/fonts/Alegreya-Variable.ttf"


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opt = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    vorher, nachher, ziel, titel = args[:4]
    a = Image.open(vorher).convert("RGB")
    b = Image.open(nachher).convert("RGB")
    if b.size != a.size:
        b = b.resize(a.size, Image.LANCZOS)
    w, h = a.size
    luecke = 8
    streifen = max(64, h // 9)
    bild = Image.new("RGB", (w * 2 + luecke, h + streifen), (42, 36, 32))
    bild.paste(a, (0, 0))
    bild.paste(b, (w + luecke, 0))
    z = ImageDraw.Draw(bild)
    try:
        gross = ImageFont.truetype(SCHRIFT, streifen // 3)
        klein = ImageFont.truetype(SCHRIFT, int(streifen / 3.6))
    except OSError:
        gross = klein = ImageFont.load_default()
    hell = (236, 226, 204)
    z.text((w // 2, h + streifen * 0.3), opt.get("links", "vorher"), font=gross, fill=hell, anchor="mm")
    z.text((w + luecke + w // 2, h + streifen * 0.3), opt.get("rechts", "nachher"), font=gross, fill=hell, anchor="mm")
    z.text((w + luecke // 2, h + streifen * 0.72), titel, font=klein, fill=(190, 178, 156), anchor="mm")
    bild.save(ziel)
    print(ziel, bild.size)


if __name__ == "__main__":
    main()
