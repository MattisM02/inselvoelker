"""Zeichnet die schematische Karte fuer docs/inselvoelker_2_0.md.

Aufruf:  python tools/karte_2_0.py   ->  docs/img/inselvoelker_2_0_karte.svg
Nur Konzeptbild, kein Spielcode. Farben aus docs/stil.md.
"""
import math
import os

S = 34                      # Kantenlaenge eines Felds in Pixeln
CX, CY = 440, 455           # Bildmitte der Karte
R = 6                       # Radius des Meeres in Feldern
W, H = 1260, 870

SEA_DEEP, SEA_FLAT = "#4f9fa3", "#74c2bb"
SAND, PARCH, INK = "#cdb994", "#f1e4c6", "#1b120b"
GOLD, WOOD = "#cfae62", "#3b2718"
TERRAIN = {
    "wald": "#5b7446", "huegel": "#b0705a", "weide": "#a8c27e",
    "acker": "#dbbd72", "gebirge": "#9b9a95", "bernstein": "#e0a63a",
    "fest": "#f1e4c6", "dorf": "#e6d5ae",
}
VOLK = {
    "Bergvolk": "#76132F", "Waldläufer": "#6C2A92",
    "Handelsliga": "#F6F1E3", "Seefahrerbund": "#4A8CD2",
}


def px(q, r):
    return CX + S * math.sqrt(3) * (q + r / 2), CY + S * 1.5 * r


def dist(a, b):
    dq, dr = a[0] - b[0], a[1] - b[1]
    return max(abs(dq), abs(dr), abs(dq + dr))


def mirror(h):
    return (-h[0] - h[1], h[1])


def rot(h):
    return (-h[0], -h[1])


land = {}
# Herzinsel
land[(0, 0)] = "fest"
for h in [(1, 0), (0, -1), (-1, 0), (0, 1)]:
    land[h] = "bernstein"
for h in [(1, -1), (-1, 1), (1, -2)]:
    land[h] = "gebirge"
land[(2, -1)] = "wald"
land[(1, 1)] = "acker"
land[(-1, 2)] = "weide"
land[(-2, 1)] = "huegel"
land[(-1, -1)] = "acker"

# Heimatinseln: Dorf, Wald, Huegel, Weide, Volksfeld
NE = [(5, -4), (5, -5), (6, -5), (6, -4), (5, -3)]
homes = {
    "Bergvolk": (NE, "gebirge"),
    "Waldläufer": ([mirror(h) for h in NE], "wald"),
    "Handelsliga": ([rot(h) for h in NE], "acker"),
    "Seefahrerbund": ([rot(mirror(h)) for h in NE], "acker"),
}
for name, (hexes, volksfeld) in homes.items():
    for h, t in zip(hexes, ["dorf", "wald", "huegel", "weide", volksfeld]):
        land[h] = t

# Eilande
islets = {(2, -4): "gebirge", (-2, 4): "gebirge", (4, 0): "acker",
          (5, 0): "gebirge", (-4, 0): "acker", (-5, 0): "gebirge"}
land.update(islets)
fog_centres = [(-4, 0), (-5, 0), (-2, 4)]

out = []
add = out.append


def hexagon(q, r, fill, stroke=SAND, sw=2, opacity=1.0, scale=1.0):
    x, y = px(q, r)
    pts = " ".join(
        f"{x + S * scale * math.cos(math.radians(60 * i - 30)):.1f},"
        f"{y + S * scale * math.sin(math.radians(60 * i - 30)):.1f}"
        for i in range(6))
    add(f'<polygon points="{pts}" fill="{fill}" stroke="{stroke}" '
        f'stroke-width="{sw}" opacity="{opacity}"/>')


def house(x, y, col, size=9):
    s = size
    pts = f"{x - s},{y + s} {x - s},{y - s * 0.2} {x},{y - s} {x + s},{y - s * 0.2} {x + s},{y + s}"
    add(f'<polygon points="{pts}" fill="{col}" stroke="{PARCH}" stroke-width="2"/>')


def ship(x, y, col):
    add(f'<path d="M{x - 11},{y + 4} L{x + 11},{y + 4} L{x + 7},{y + 10} L{x - 7},{y + 10} Z" '
        f'fill="{WOOD}"/>')
    add(f'<path d="M{x - 1},{y + 3} L{x - 1},{y - 12} L{x + 10},{y + 3} Z" fill="{col}" '
        f'stroke="{PARCH}" stroke-width="1.5"/>')


def label(x, y, text, anchor="middle", size=15, bold=True):
    w = len(text) * size * 0.56 + 16
    x0 = x - w / 2 if anchor == "middle" else (x - 8 if anchor == "start" else x - w + 8)
    add(f'<rect x="{x0:.0f}" y="{y - size - 3}" width="{w:.0f}" height="{size + 11}" rx="7" '
        f'fill="{PARCH}" stroke="#8a6a3f" stroke-width="1.5"/>')
    add(f'<text x="{x}" y="{y + 2}" text-anchor="{anchor}" font-size="{size}" '
        f'font-weight="{"700" if bold else "400"}" fill="{INK}">{text}</text>')


add(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" '
    f'font-family="Segoe UI, Verdana, sans-serif">')
add(f'<rect width="{W}" height="{H}" fill="#e9dab8"/>')
add(f'<text x="30" y="40" font-size="26" font-weight="700" fill="{INK}">'
    f'Inselvölker 2.0 – Karte im Schema (4 Spieler)</text>')

# Meer
all_hex = [(q, r) for q in range(-R, R + 1) for r in range(-R, R + 1)
           if dist((q, r), (0, 0)) <= R]
for h in all_hex:
    if h in land:
        continue
    near = any(dist(h, l) == 1 for l in land)
    hexagon(*h, SEA_FLAT if near else SEA_DEEP, stroke="#5fb0ae", sw=1)
# Land
for h, t in land.items():
    hexagon(*h, TERRAIN[t])
    x, y = px(*h)
    if t == "bernstein":
        add(f'<polygon points="{x},{y - 22} {x + 6},{y - 15} {x},{y - 8} {x - 6},{y - 15}" '
            f'fill="#fff1c4"/>')
    if t == "fest":
        add(f'<circle cx="{x}" cy="{y}" r="15" fill="{GOLD}"/>')
        add(f'<path d="M{x - 9},{y + 6} L{x - 9},{y - 6} L{x - 4},{y} L{x},{y - 8} L{x + 4},{y} '
            f'L{x + 9},{y - 6} L{x + 9},{y + 6} Z" fill="{WOOD}"/>')

# Doerfer
for name, (hexes, _) in homes.items():
    x, y = px(*hexes[0])
    house(x, y, VOLK[name], 12)

# Seewege (gestrichelt) und Schiffe
for route, col in [([(5, -4), (4, -3), (3, -2), (2, -1)], VOLK["Bergvolk"]),
                   ([(1, 4), (1, 3), (1, 2), (1, 1)], VOLK["Seefahrerbund"])]:
    pts = " ".join(f"{px(*h)[0]:.0f},{px(*h)[1]:.0f}" for h in route)
    add(f'<polyline points="{pts}" fill="none" stroke="{PARCH}" stroke-width="4" '
        f'stroke-dasharray="3 9" stroke-linecap="round"/>')
ship(*px(4, -3), VOLK["Bergvolk"])
ship(*px(1, 2), VOLK["Seefahrerbund"])

# Beispielgebaeude auf der Herzinsel
x, y = px(2, -1); house(x, y, VOLK["Bergvolk"])
x, y = px(1, -1); house(x, y, VOLK["Bergvolk"])
x, y = px(1, 0); house(x - 11, y + 6, VOLK["Bergvolk"], 8); house(x + 11, y + 6, VOLK["Seefahrerbund"], 8)
x, y = px(1, 1); house(x, y, VOLK["Seefahrerbund"])

# Sturm auf einem Bernsteinfeld
x, y = px(-1, 0)
for dx, dy, rr in [(-9, 4, 10), (3, -2, 13), (13, 6, 9)]:
    add(f'<circle cx="{x + dx}" cy="{y + dy}" r="{rr}" fill="#5d626c"/>')

# Haendlerboot
x, y = px(3, 1)
ship(x, y, GOLD)

# Nebel
for h in all_hex:
    if any(dist(h, c) <= 1 for c in fog_centres):
        hexagon(*h, "#efe9dc", stroke="#efe9dc", sw=1, opacity=0.86)
for c in fog_centres:
    x, y = px(*c)
    add(f'<text x="{x}" y="{y + 8}" text-anchor="middle" font-size="24" font-weight="700" '
        f'fill="#8a6a3f">?</text>')

# Beschriftung
label(CX, CY - 3.9 * S, "Herzinsel")
x, y = px(6, -5); label(x - 10, y - 46, "Heimat Bergvolk")
x, y = px(-1, -5); label(x - 20, y - 46, "Heimat Waldläufer")
x, y = px(-6, 5); label(x + 20, y + 58, "Heimat Handelsliga")
x, y = px(1, 5); label(x + 20, y + 58, "Heimat Seefahrerbund")
x, y = px(5, 0); label(x - 26, y + 50, "Eiland", size=13)
x, y = px(2, -4); label(x, y - 44, "Eiland", size=13)
x, y = px(-5, 0); label(x + 28, y - 78, "Nebel", size=13)
x, y = px(3, 1); label(x, y + 34, "Händler", size=13)
x, y = px(-1, 0); label(x - 62, y - 30, "Sturm", size=13)

# Legende
LX, LY = 900, 90
add(f'<rect x="{LX - 20}" y="{LY - 30}" width="360" height="760" rx="12" fill="{PARCH}" '
    f'stroke="#8a6a3f" stroke-width="2"/>')
add(f'<text x="{LX}" y="{LY}" font-size="19" font-weight="700" fill="{INK}">Legende</text>')
rows = [
    ("wald", "Wald → Sägemühle → Holz"),
    ("huegel", "Hügel → Lehmgrube → Lehm"),
    ("weide", "Weide → Bauernhof → Wolle"),
    ("acker", "Acker → Mühle → Getreide"),
    ("gebirge", "Gebirge → Stollen → Stein"),
    ("bernstein", "Bernsteinfeld (nur Herzinsel)"),
    ("fest", "Festplatz: hier wächst das Wahrzeichen"),
]
yy = LY + 34
for key, text in rows:
    add(f'<rect x="{LX}" y="{yy - 15}" width="26" height="20" rx="4" fill="{TERRAIN[key]}" '
        f'stroke="{SAND}" stroke-width="2"/>')
    add(f'<text x="{LX + 38}" y="{yy}" font-size="14.5" fill="{INK}">{text}</text>')
    yy += 31
house(LX + 13, yy - 4, VOLK["Bergvolk"], 9)
add(f'<text x="{LX + 38}" y="{yy}" font-size="14.5" fill="{INK}">Dorf oder Gebäude (Farbe = Volk)</text>')
yy += 31
ship(LX + 13, yy - 6, VOLK["Seefahrerbund"])
add(f'<text x="{LX + 38}" y="{yy}" font-size="14.5" fill="{INK}">Schiff, gepunktet: Seeweg</text>')
yy += 31
ship(LX + 13, yy - 6, GOLD)
add(f'<text x="{LX + 38}" y="{yy}" font-size="14.5" fill="{INK}">Boot des Fahrenden Händlers</text>')
yy += 31
for dx, dy, rr in [(-6, 0, 7), (3, -3, 9), (10, 2, 6)]:
    add(f'<circle cx="{LX + 11 + dx}" cy="{yy - 5 + dy}" r="{rr}" fill="#5d626c"/>')
add(f'<text x="{LX + 38}" y="{yy}" font-size="14.5" fill="{INK}">Sturm: Feld liefert nichts</text>')
yy += 31
add(f'<rect x="{LX}" y="{yy - 15}" width="26" height="20" rx="4" fill="#efe9dc" stroke="#8a6a3f" '
    f'stroke-width="1"/>')
add(f'<text x="{LX + 38}" y="{yy}" font-size="14.5" fill="{INK}">Nebel: noch nicht entdeckt</text>')
yy += 44
notes = [
    "So liest man die Karte:",
    "• Jeder startet auf seiner kleinen",
    "  Heimatinsel (Dorf + 4 Felder).",
    "• Dazwischen liegt Meer im Nebel.",
    "  Schiffe decken es auf.",
    "• Eilande bringen Stein, Getreide",
    "  und Fundstücke.",
    "• In der Mitte die Herzinsel mit",
    "  4 Bernsteinfeldern. Jedes Feld dort",
    "  hat 2 Bauplätze für 2 Völker.",
    "• Wer sein Wahrzeichen auf dem",
    "  Festplatz vollendet, gewinnt.",
]
for i, t in enumerate(notes):
    add(f'<text x="{LX}" y="{yy}" font-size="14.5" font-weight="{"700" if i == 0 else "400"}" '
        f'fill="{INK}" xml:space="preserve">{t}</text>')
    yy += 23
add("</svg>")

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
target = os.path.join(root, "docs", "img", "inselvoelker_2_0_karte.svg")
os.makedirs(os.path.dirname(target), exist_ok=True)
with open(target, "w", encoding="utf-8") as f:
    f.write("\n".join(out))
print(target)
