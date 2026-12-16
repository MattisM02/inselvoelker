"""Titelschrift ohne Ziffern erzeugen (QA2 S4: die 1 der Cinzel Decorative sieht aus wie ein I).

Nimmt CinzelDecorative-Bold.ttf, entfernt die Ziffern 0-9 aus der Zeichentabelle und benennt die Schrift um
(die OFL verbietet den Namen „Cinzel“ für veränderte Fassungen). Godot zeichnet Ziffern dann mit der
Rückfallschrift font_bold() (Alegreya Bold, klare 1). Aufruf: python tools/make_title_font.py
"""
from pathlib import Path

from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent.parent / "assets" / "fonts"
SRC = ROOT / "CinzelDecorative-Bold.ttf"
DST = ROOT / "InselTitel-Bold.ttf"
FAMILY = "Insel Titel"

font = TTFont(SRC)
for table in font["cmap"].tables:
    for cp in range(0x30, 0x3A):
        table.cmap.pop(cp, None)
names = font["name"]
for rec in list(names.names):
    if rec.nameID in (1, 16):
        rec.string = FAMILY
    elif rec.nameID in (3, 4):
        rec.string = FAMILY + " Bold"
    elif rec.nameID == 6:
        rec.string = FAMILY.replace(" ", "") + "-Bold"
font.save(DST)
print("geschrieben:", DST)
