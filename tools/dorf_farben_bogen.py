"""Aufbau NEU, Farbstimmung: Vergleichsbogen und Messwerte zu tools/dorf_farben_shots.tscn.

Aufruf:
  python tools/dorf_farben_bogen.py <ordner_a> <ordner_b> [<ordner_c> ...] --namen vorher,nachher --out <ordner>

Je Motiv entsteht ein Bild mit den Fassungen nebeneinander; die Beschriftung steht als eigener Streifen UNTER
dem Bild (nie über der gezeigten Stelle). Dazu eine Tabelle je Fassung: mittlere Sättigung (HSV, %), Anteil sehr
satter Bildpunkte (S > 0,8 bei V > 0,3), Anteil ausgebrannter (ein Kanal >= 254) und abgesoffener (alle <= 2)
Bildpunkte, 2. und 98. Perzentil der Helligkeit.
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont


def messen(pfad):
    a = np.asarray(Image.open(pfad).convert("RGB"), dtype=np.float32) / 255.0
    mx = a.max(axis=2)
    mn = a.min(axis=2)
    s = np.where(mx > 1e-4, (mx - mn) / np.maximum(mx, 1e-4), 0.0)
    y = a @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)
    return {
        "sat": 100.0 * float(s.mean()),
        "grell": 100.0 * float(((s > 0.8) & (mx > 0.3)).mean()),
        "hell": 100.0 * float((mx >= 254.0 / 255.0).mean()),
        "dunkel": 100.0 * float((mx <= 2.0 / 255.0).mean()),
        "p2": float(np.percentile(y, 2)),
        "p98": float(np.percentile(y, 98)),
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
    motive = sorted(f for f in os.listdir(arg.ordner[0]) if f.endswith(".png") and f[:2].isdigit())
    summe = {n: [] for n in namen}
    print("%-22s %-10s %6s %6s %6s %6s %5s %5s" % ("Motiv", "Fassung", "Sätt.", "grell", "hell", "dunkel", "p2", "p98"))
    for m in motive:
        bilder = []
        for o, n in zip(arg.ordner, namen):
            pfad = os.path.join(o, m)
            if not os.path.exists(pfad):
                sys.exit("fehlt: " + pfad)
            w = messen(pfad)
            summe[n].append(w)
            print("%-22s %-10s %6.1f %6.2f %6.2f %6.2f %5.2f %5.2f" % (m[:-4], n, w["sat"], w["grell"], w["hell"], w["dunkel"], w["p2"], w["p98"]))
            bilder.append(Image.open(pfad).convert("RGB"))
        if arg.out:
            os.makedirs(arg.out, exist_ok=True)
            b = arg.breite
            h = round(bilder[0].height * b / bilder[0].width)
            streifen = 56
            luecke = 8
            bogen = Image.new("RGB", (b * len(bilder) + luecke * (len(bilder) - 1), h + streifen), (38, 32, 27))
            z = ImageDraw.Draw(bogen)
            f = schrift(30)
            for i, (bild, n) in enumerate(zip(bilder, namen)):
                x = i * (b + luecke)
                bogen.paste(bild.resize((b, h), Image.LANCZOS), (x, 0))
                text = "%s  ·  %s" % (n, m[3:-4].replace("_", " "))
                z.text((x + b // 2, h + streifen // 2), text, font=f, fill=(240, 228, 205), anchor="mm")
            bogen.save(os.path.join(arg.out, m[:-4] + ".jpg"), quality=92)
    print("--- Mittel über %d Motive" % len(motive))
    for n in namen:
        print("%-10s Sätt. %5.1f  grell %5.2f  hell %5.2f  dunkel %5.2f  p2 %4.2f  p98 %4.2f" % (
            n, *[float(np.mean([w[k] for w in summe[n]])) for k in ("sat", "grell", "hell", "dunkel", "p2", "p98")]))


if __name__ == "__main__":
    main()
