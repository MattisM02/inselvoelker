"""Zeichnet den Beispiel-Produktionsbaum fuer docs/inselvoelker_2_0_produktion.md.

Aufruf:  python tools/produktionsbaum_2_0.py  ->  docs/img/inselvoelker_2_0_produktionsbaum.svg
Nur Konzeptbild, kein Spielcode. Farben aus docs/stil.md.
"""
import os

W, H = 1240, 700
PARCH, INK, EDGE, LINE = "#f1e4c6", "#1b120b", "#8a6a3f", "#7a5a36"
COL = {"holz": "#5b7446", "lehm": "#b0705a", "wolle": "#a8c27e", "korn": "#dbbd72",
       "stein": "#9b9a95", "bern": "#e0a63a", "ziel": "#cfae62"}
X = [40, 440, 840]
BW, BH = 340, 62


def y(row):
    return 120 + row * 92


# Spalte, Zeile, Farbe, Titel, Unterzeile
nodes = {
    "holz": (0, 0, "holz", "Holz", "Sägemühle auf Wald"),
    "lehm": (0, 1, "lehm", "Lehm", "Lehmgrube auf Hügel"),
    "wolle": (0, 2, "wolle", "Wolle", "Bauernhof auf Weide"),
    "korn": (0, 3, "korn", "Getreide", "Mühle auf Acker"),
    "stein": (0, 4, "stein", "Stein", "Stollen auf Gebirge"),
    "bern": (0, 5, "bern", "Bernstein", "Bernsteinhütte, nur Herzinsel"),
    "bretter": (1, 0, "holz", "Bretter", "Zimmerei: 2 Holz → 1"),
    "ziegel": (1, 1, "lehm", "Ziegel", "Ziegelei: 2 Lehm → 1"),
    "tuch": (1, 2, "wolle", "Tuch", "Weberei: 2 Wolle → 1"),
    "brot": (1, 3, "korn", "Brot", "Backhaus: 2 Getreide → 1"),
    "stein2": (1, 4, "stein", "Stein", "ohne Werkstatt nutzbar"),
    "schmuck": (1, 5, "bern", "Schmuck", "Goldschmiede: 1 Bernstein + 1 Tuch → 1"),
    "schiff": (2, 0, "ziel", "Schiff und Laderaum", "Bretter + Tuch"),
    "ausbau": (2, 1, "ziel", "Ausbau auf Stufe 2 und 3", "Ziegel + Stein, später Bretter"),
    "lehre": (2, 2, "ziel", "Skilltree (Lehrgeld)", "Brot + Tuch"),
    "wz1": (2, 3, "ziel", "Wahrzeichen Stufe 1", "4 Bretter + 4 Ziegel"),
    "wz2": (2, 4, "ziel", "Wahrzeichen Stufe 2", "6 Stein + 4 Brot + 3 Bernstein"),
    "wz3": (2, 5, "ziel", "Wahrzeichen Stufe 3 = Sieg", "5 Schmuck"),
}
edges = [
    ("holz", "bretter"), ("lehm", "ziegel"), ("wolle", "tuch"), ("korn", "brot"),
    ("stein", "stein2"), ("bern", "schmuck"), ("bern", "wz2"),
    ("bretter", "schiff"), ("bretter", "ausbau"), ("bretter", "wz1"),
    ("ziegel", "ausbau"), ("ziegel", "wz1"),
    ("tuch", "schiff"), ("tuch", "lehre"),
    ("brot", "lehre"), ("brot", "wz2"),
    ("stein2", "ausbau"), ("stein2", "wz2"),
    ("schmuck", "wz3"),
]

out = []
add = out.append
add(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" '
    f'font-family="Segoe UI, Verdana, sans-serif">')
add(f'<rect width="{W}" height="{H}" fill="#e9dab8"/>')
add(f'<text x="40" y="42" font-size="26" font-weight="700" fill="{INK}">'
    f'Inselvölker 2.0 – Beispiel-Produktionsbaum</text>')
for i, t in enumerate(["1 · Rohstoff (Gebäude auf dem Feld)", "2 · Ware (Werkstatt)",
                       "3 · Wofür man es braucht"]):
    add(f'<text x="{X[i]}" y="92" font-size="17" font-weight="700" fill="{LINE}">{t}</text>')

for a, b in edges:
    ca, ra = nodes[a][0], nodes[a][1]
    cb, rb = nodes[b][0], nodes[b][1]
    x1, y1 = X[ca] + BW, y(ra) + BH / 2
    x2, y2 = X[cb], y(rb) + BH / 2
    if cb - ca == 2:          # Bernstein direkt zum Wahrzeichen: unter der Mittelspalte entlang
        ym = y(5) + BH + 22
        add(f'<path d="M{x1},{y1 + 14} C{x1 + 40},{ym} {x1 + 40},{ym} {x1 + 80},{ym} '
            f'L{x2 - 60},{ym} C{x2 - 20},{ym} {x2 - 30},{y2 + 12} {x2},{y2 + 12}" fill="none" '
            f'stroke="{LINE}" stroke-width="2.5" stroke-dasharray="6 6" opacity="0.8"/>')
        continue
    mx = (x1 + x2) / 2
    add(f'<path d="M{x1},{y1} C{mx},{y1} {mx},{y2} {x2},{y2}" fill="none" stroke="{LINE}" '
        f'stroke-width="2.5" opacity="0.75"/>')
    add(f'<circle cx="{x2}" cy="{y2}" r="4.5" fill="{LINE}"/>')

for key, (c, r, col, title, sub) in nodes.items():
    x0, y0 = X[c], y(r)
    dash = ' stroke-dasharray="5 5"' if key == "stein2" else ""
    add(f'<rect x="{x0}" y="{y0}" width="{BW}" height="{BH}" rx="10" fill="{PARCH}" '
        f'stroke="{EDGE}" stroke-width="2"{dash}/>')
    add(f'<rect x="{x0 + 8}" y="{y0 + 8}" width="16" height="{BH - 16}" rx="5" fill="{COL[col]}"/>')
    add(f'<text x="{x0 + 36}" y="{y0 + 27}" font-size="17" font-weight="700" fill="{INK}">{title}</text>')
    add(f'<text x="{x0 + 36}" y="{y0 + 48}" font-size="13.5" fill="{INK}">{sub}</text>')

add(f'<text x="40" y="{H - 16}" font-size="14" fill="{INK}">Jede Stufe eines Gebäudes verdoppelt '
    f'seine Menge je Zug (1 · 2 · 4). Alles läuft von selbst, sobald es gebaut ist. '
    f'Gestrichelt: Bernstein geht auch direkt ins Wahrzeichen.</text>')
add("</svg>")

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
target = os.path.join(root, "docs", "img", "inselvoelker_2_0_produktionsbaum.svg")
with open(target, "w", encoding="utf-8") as f:
    f.write("\n".join(out))
print(target)
