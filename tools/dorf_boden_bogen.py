"""Aufbau NEU, Boden: Vergleichsbogen und Messwerte zu tools/dorf_boden_shots.tscn.

Aufruf:
  python tools/dorf_boden_bogen.py <ordner_a> <ordner_b> [...] --namen vorher,nachher --out <ordner>

Je Motiv entsteht ein Bild mit den Fassungen nebeneinander; die Beschriftung steht als eigener Streifen UNTER
dem Bild (nie über der gezeigten Stelle). Dazu Messwerte auf einem Stück freier Wiese je Blick (FELD, in Bildpunkten
bei 1600 x 900), jeweils als Streuung der Helligkeit in Prozent ihres Mittels:
  Struktur  feiner als etwa 4 Bildpunkte (Büschel, Krumen) – soll da sein, sonst ist die Fläche glatt;
  Kräusel   Wellen von etwa 8 bis 32 Bildpunkten (das Relief im Licht) – nachts wenig, sonst wirkt es wie ein Teich;
  Wolken    weiche Flecken darüber (bis zum Rand des Felds) – nachts wenig, sonst wirken sie wie Spiegelungen.
Dazu „B/G“: Blau im Verhältnis zu Grün (über 1 kippt Gras ins Türkise) und die mittlere Helligkeit des Felds.
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

# Freie Wiese je Blick: links, oben, rechts, unten (ohne Gebäude, Bäume und deren Schatten).
FELD = {
    "weit": (640, 520, 740, 600),
    "flach": (560, 520, 700, 600),
    "dorf": (1080, 420, 1300, 560),
    "nah": (90, 470, 330, 620),
}


def weich(y, sigma):
    r = int(sigma * 3) + 1
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    k /= k.sum()
    p = np.pad(y, r, mode="reflect")
    p = np.apply_along_axis(lambda v: np.convolve(v, k, mode="valid"), 0, p)
    return np.apply_along_axis(lambda v: np.convolve(v, k, mode="valid"), 1, p)


def messen(pfad, blick):
    a = np.asarray(Image.open(pfad).convert("RGB"), dtype=np.float64) / 255.0
    l, o, r, u = FELD[blick]
    f = a[o:u, l:r]
    y = f @ np.array([0.2126, 0.7152, 0.0722])
    m = max(float(y.mean()), 1e-4)
    w2 = weich(y, 2.0)
    w16 = weich(y, 16.0)
    return {
        "struktur": 100.0 * float((y - w2).std()) / m,
        "kraeusel": 100.0 * float((w2 - w16).std()) / m,
        "wolken": 100.0 * float(w16.std()) / m,
        "bg": float(f[:, :, 2].mean() / max(f[:, :, 1].mean(), 1e-4)),
        "hell": m,
    }


def schrift(groesse):
    for name in ("C:/Windows/Fonts/segoeuib.ttf", "C:/Windows/Fonts/arialbd.ttf"):
        if os.path.exists(name):
            return ImageFont.truetype(name, groesse)
    return ImageFont.load_default()


def main():
    p = argparse.ArgumentParser()
    p.add_argument("ordner", nargs="+")
    p.add_argument("--namen", default="")
    p.add_argument("--out", default="")
    p.add_argument("--breite", type=int, default=1280)
    arg = p.parse_args()
    namen = arg.namen.split(",") if arg.namen else [os.path.basename(o.rstrip("/\\")) for o in arg.ordner]
    motive = sorted(f for f in os.listdir(arg.ordner[0]) if f.endswith(".png") and f[:-4].rsplit("_", 1)[-1] in FELD)
    if arg.out:
        os.makedirs(arg.out, exist_ok=True)
    print("%-20s %-10s %8s %8s %8s %6s %6s" % ("Motiv", "Fassung", "Struktur", "Kräusel", "Wolken", "B/G", "hell"))
    for m in motive:
        blick = m[:-4].rsplit("_", 1)[-1]
        bilder = []
        for o, n in zip(arg.ordner, namen):
            pfad = os.path.join(o, m)
            if not os.path.exists(pfad):
                sys.exit("fehlt: " + pfad)
            w = messen(pfad, blick)
            print("%-20s %-10s %8.2f %8.2f %8.2f %6.2f %6.3f" % (m[:-4], n, w["struktur"], w["kraeusel"], w["wolken"], w["bg"], w["hell"]))
            bilder.append(Image.open(pfad).convert("RGB"))
        if not arg.out:
            continue
        b = arg.breite
        h = b * bilder[0].height // bilder[0].width
        streifen = 56
        bogen = Image.new("RGB", (b * len(bilder) + 8 * (len(bilder) - 1), h + streifen), (34, 26, 17))
        z = ImageDraw.Draw(bogen)
        for i, (bild, n) in enumerate(zip(bilder, namen)):
            x = i * (b + 8)
            bogen.paste(bild.resize((b, h), Image.LANCZOS), (x, 0))
            z.text((x + 18, h + 10), "%s – %s" % (n, m[:-4].replace("_", " ")), font=schrift(28), fill=(240, 226, 196))
        bogen.save(os.path.join(arg.out, "vergleich_" + m))


if __name__ == "__main__":
    main()
