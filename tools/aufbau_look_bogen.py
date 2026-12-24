"""Aufbau NEU, Grafik: Vorher/Nachher-Kontaktbogen aus tools/aufbau_look_shots.tscn.

Je Motiv eine Zeile: links vorher, rechts nachher. Die Beschriftung steht als eigener Streifen UNTER dem Bild,
nie über der gezeigten Stelle.

Aufruf: python tools/aufbau_look_bogen.py <vorher-ordner> <nachher-ordner> <ziel.png> [Titel rechts]
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

MOTIVE = [
    ("01_start", "Start: Dorfplatz und Landschaften"),
    ("02_weit", "Weit herausgezoomt"),
    ("03_dorf", "Dorf, übliche Höhe"),
    ("04_nah", "Dorf nah"),
    ("05_ganz_nah", "Ganz nah: Häuser am Boden"),
    ("06_waldrand", "Waldrand: Bäume am Boden"),
    ("07_abend", "Abend"),
]
BREITE = 960
STREIFEN = 44
RAND = 12
PAPIER = (243, 234, 218)
TINTE = (74, 52, 34)


def schrift(groesse):
    for name in ("C:/Windows/Fonts/segoeui.ttf", "C:/Windows/Fonts/arial.ttf"):
        if os.path.exists(name):
            return ImageFont.truetype(name, groesse)
    return ImageFont.load_default()


def main():
    vorher, nachher, ziel = sys.argv[1], sys.argv[2], sys.argv[3]
    rechts = sys.argv[4] if len(sys.argv) > 4 else "nachher"
    f = schrift(22)
    zeilen = []
    for key, text in MOTIVE:
        a = os.path.join(vorher, key + ".png")
        b = os.path.join(nachher, key + ".png")
        if os.path.exists(a) and os.path.exists(b):
            zeilen.append((Image.open(a).convert("RGB"), Image.open(b).convert("RGB"), text))
    if not zeilen:
        sys.exit("keine Bilder gefunden")
    h = int(zeilen[0][0].height * BREITE / zeilen[0][0].width)
    bogen = Image.new("RGB", (RAND * 3 + BREITE * 2, RAND + len(zeilen) * (h + STREIFEN + RAND)), PAPIER)
    d = ImageDraw.Draw(bogen)
    y = RAND
    for a, b, text in zeilen:
        for i, (bild, seite) in enumerate(((a, "vorher"), (b, rechts))):
            x = RAND + i * (BREITE + RAND)
            bogen.paste(bild.resize((BREITE, h), Image.LANCZOS), (x, y))
            d.text((x + 8, y + h + 9), "%s  ·  %s" % (seite, text), font=f, fill=TINTE)
        y += h + STREIFEN + RAND
    bogen.save(ziel)
    print(ziel, bogen.size)


if __name__ == "__main__":
    main()
