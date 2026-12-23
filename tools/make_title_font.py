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

# Kaputte Paar-Unterschneidungen der Vorlage (Kritik 23.12. F6): h → e/é/i-Akzente/E, i/j → E und o → o stehen
# mit -384 bzw. -464 Einheiten (fast ein halber Buchstabe) in der Tabelle; in „WELCHER“ lief das E ins H.
# Solche Einzelpaare fallen weg, dann gilt die normale Klassen-Unterschneidung (h → e: -3).
BROKEN_KERN = -300
removed = 0
for lookup in font["GPOS"].table.LookupList.Lookup:
    for sub in lookup.SubTable:
        sub = getattr(sub, "ExtSubTable", sub)
        if getattr(sub, "Format", 0) != 1:
            continue
        for pair_set in sub.PairSet:
            keep = [r for r in pair_set.PairValueRecord
                    if r.Value1 is None or getattr(r.Value1, "XAdvance", 0) > BROKEN_KERN]
            removed += len(pair_set.PairValueRecord) - len(keep)
            pair_set.PairValueRecord = keep
            pair_set.PairValueCount = len(keep)
print("entfernte Paare:", removed)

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
