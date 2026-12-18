"""Zeichnet das Bild zu Fassung 3: Archipel mit Heimatinseln, Seewegen, Hauptinsel, Monumenten.

Aufruf:  python tools/archipel_2_0.py  ->  docs/img/inselvoelker_2_0_archipel.svg
Nur Konzeptbild, kein Spielcode. Farben aus docs/stil.md.
"""
import math
import os

W, H = 1400, 880
S = 33
CX, CY = 440, 470
R = 6
SAND, PARCH, INK, EDGE, WOOD, GOLD = "#cdb994", "#f1e4c6", "#1b120b", "#8a6a3f", "#3b2718", "#cfae62"
T = {"wald": "#5b7446", "huegel": "#b0705a", "weide": "#a8c27e", "acker": "#dbbd72",
     "gebirge": "#9b9a95", "markt": "#f1e4c6"}
V = {"Bergvolk": "#76132F", "Waldläufer": "#6C2A92", "Handelsliga": "#F6F1E3",
     "Seefahrerbund": "#4A8CD2"}

out = []
add = out.append


def px(q, r):
    return CX + S * math.sqrt(3) * (q + r / 2), CY + S * 1.5 * r


def dist(a, b):
    dq, dr = a[0] - b[0], a[1] - b[1]
    return max(abs(dq), abs(dr), abs(dq + dr))


def corners(h):
    x, y = px(*h)
    return [(x + S * math.cos(math.radians(60 * i - 30)), y + S * math.sin(math.radians(60 * i - 30)))
            for i in range(6)]


def hexagon(h, fill, stroke=SAND, sw=2):
    pts = " ".join(f"{x:.1f},{y:.1f}" for x, y in corners(h))
    add(f'<polygon points="{pts}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>')


def house(x, y, col, s=9):
    pts = f"{x - s},{y + s} {x - s},{y - s * 0.2} {x},{y - s} {x + s},{y - s * 0.2} {x + s},{y + s}"
    add(f'<polygon points="{pts}" fill="{col}" stroke="{PARCH}" stroke-width="2"/>')


def text(x, y, t, size=14, bold=False, anchor="middle", fill=INK):
    add(f'<text x="{x:.0f}" y="{y:.0f}" text-anchor="{anchor}" font-size="{size}" '
        f'font-weight="{"700" if bold else "400"}" fill="{fill}">{t}</text>')


def tag(x, y, t, size=14):
    w = len(t) * size * 0.56 + 16
    add(f'<rect x="{x - w / 2:.0f}" y="{y - size - 3:.0f}" width="{w:.0f}" height="{size + 11}" '
        f'rx="7" fill="{PARCH}" stroke="{EDGE}" stroke-width="1.5"/>')
    text(x, y + 2, t, size, True)


def ship(x, y, col):
    add(f'<path d="M{x - 11:.0f},{y + 4:.0f} L{x + 11:.0f},{y + 4:.0f} L{x + 7:.0f},{y + 10:.0f} '
        f'L{x - 7:.0f},{y + 10:.0f} Z" fill="{WOOD}"/>')
    add(f'<path d="M{x - 1:.0f},{y + 3:.0f} L{x - 1:.0f},{y - 12:.0f} L{x + 10:.0f},{y + 3:.0f} Z" '
        f'fill="{col}" stroke="{PARCH}" stroke-width="1.5"/>')


def mirror(h):
    return (-h[0] - h[1], h[1])


def rot(h):
    return (-h[0], -h[1])


land, number = {}, {}
main = [(0, 0), (1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1)]
for h, t, n in zip(main, ["markt", "gebirge", "acker", "huegel", "gebirge", "wald", "weide"],
                   [None, 6, 8, 5, 8, 9, 6]):
    land[h], number[h] = t, n
NE = [(5, -4), (5, -5), (6, -5), (6, -4), (5, -3)]
homes = {   # Name: (Felder, Landschaften: Staerke doppelt, ein Rohstoff fehlt)
    "Bergvolk": (NE, ["gebirge", "wald", "huegel", "weide", "gebirge"]),
    "Waldläufer": ([mirror(h) for h in NE], ["wald", "huegel", "acker", "gebirge", "wald"]),
    "Handelsliga": ([rot(h) for h in NE], ["acker", "wald", "weide", "gebirge", "acker"]),
    "Seefahrerbund": ([rot(mirror(h)) for h in NE], ["weide", "wald", "huegel", "acker", "weide"]),
}
for name, (hexes, ts) in homes.items():
    for h, t, n in zip(hexes, ts, [9, 4, 10, 3, 5]):
        land[h], number[h] = t, n
for h, t, n in [((2, -4), "gebirge", 11), ((-2, 4), "huegel", 4), ((4, 0), "acker", 10),
                ((-4, 0), "weide", 3)]:
    land[h], number[h] = t, n

add(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" '
    f'font-family="Segoe UI, Verdana, sans-serif">')
add(f'<rect width="{W}" height="{H}" fill="#e9dab8"/>')
text(30, 42, "Inselvölker 2.0, Fassung 3 – Archipel, Seewege, Monumente", 26, True, "start")

for q in range(-R, R + 1):
    for r in range(-R, R + 1):
        h = (q, r)
        if dist(h, (0, 0)) <= R and h not in land:
            near = any(dist(h, l) == 1 for l in land)
            hexagon(h, "#74c2bb" if near else "#4f9fa3", "#5fb0ae", 1)
for h, t in land.items():
    hexagon(h, T[t])
    x, y = px(*h)
    if number[h]:
        add(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="11" fill="{PARCH}"/>')
        text(x, y + 5, number[h], 13, True, fill="#a33a2a" if number[h] in (6, 8) else INK)
    else:
        add(f'<rect x="{x - 13:.0f}" y="{y - 4:.0f}" width="26" height="14" fill="{WOOD}"/>')
        add(f'<path d="M{x - 17:.0f},{y - 4:.0f} L{x:.0f},{y - 16:.0f} L{x + 17:.0f},{y - 4:.0f} Z" '
            f'fill="{GOLD}"/>')

# Doerfer, Haefen und Seewege
main_corners = [c for h in main[1:] for c in corners(h)]
for name, (hexes, _) in homes.items():
    cand = [c for h in hexes for c in corners(h)]
    v = min(cand, key=lambda c: math.hypot(c[0] - CX, c[1] - CY))
    t = min(main_corners, key=lambda c: math.hypot(c[0] - v[0], c[1] - v[1]))
    add(f'<line x1="{v[0]:.0f}" y1="{v[1]:.0f}" x2="{t[0]:.0f}" y2="{t[1]:.0f}" stroke="{PARCH}" '
        f'stroke-width="4" stroke-dasharray="3 9" stroke-linecap="round"/>')
    ship((v[0] + t[0]) / 2, (v[1] + t[1]) / 2 - 2, V[name])
    house(v[0], v[1], V[name], 11)
    house(t[0], t[1], V[name], 8)
    if name == "Seefahrerbund":          # zweiter Seeweg zu einem Eiland
        e = min(corners((-2, 4)), key=lambda c: math.hypot(c[0] - v[0], c[1] - v[1]))
        add(f'<line x1="{v[0]:.0f}" y1="{v[1]:.0f}" x2="{e[0]:.0f}" y2="{e[1]:.0f}" stroke="{PARCH}" '
            f'stroke-width="4" stroke-dasharray="3 9" stroke-linecap="round"/>')
        house(e[0], e[1], V[name], 8)

tag(CX, CY - 2.5 * S, "Hauptinsel mit Marktplatz")
x, y = px(6, -5); tag(x - 10, y - 46, "Heimat Bergvolk")
x, y = px(-1, -5); tag(x - 20, y - 46, "Heimat Waldläufer")
x, y = px(-6, 5); tag(x + 20, y + 58, "Heimat Handelsliga")
x, y = px(1, 5); tag(x + 20, y + 58, "Heimat Seefahrerbund")
x, y = px(4, 0); tag(x + 18, y + 48, "Eiland", 13)
x, y = px(2, -4); tag(x, y - 42, "Eiland", 13)
text(40, H - 44, "Gepunktet: Seeweg mit Frachter (Laderaum 4 Güter je Zug). Rote Zahlen 6 und 8 gibt es "
     "nur auf der Hauptinsel.", 14.5, False, "start")
text(40, H - 22, "Jede Heimatinsel hat einen Rohstoff doppelt und einen gar nicht.", 14.5, False, "start")

# ---------- Monumente ----------
PX, PY, CW, CH = 890, 80, 238, 372
text(PX, PY - 12, "Monumente der Völker", 19, True, "start")
cards = [
    ("Bergvolk", "Bergfried", ["1: 4 Ziegel, 2 Quader", "2: 6 Quader, 3 Bretter", "3: 10 Quader, 4 Brot"],
     "Stärke Stein · es fehlt Getreide"),
    ("Waldläufer", "Baumhalle", ["1: 6 Bretter", "2: 6 Bretter, 4 Tuch", "3: 8 Bretter, 4 Brot, 2 Quader"],
     "Stärke Holz · es fehlt Wolle"),
    ("Handelsliga", "Großes Kontor", ["1: 4 Bretter, 4 Ziegel", "2: je 2 von vier Waren",
                                      "3: je 3 von allen fünf Waren"], "Stärke Getreide · es fehlt Lehm"),
    ("Seefahrerbund", "Leuchtturm", ["1: 4 Ziegel, 2 Bretter", "2: 4 Tuch, 4 Bretter",
                                     "3: 6 Quader, 4 Tuch"], "Stärke Wolle · es fehlt Stein"),
]
STONE, LINE = "#b9b6ad", "#7a5a36"
for i, (volk, name, steps, note) in enumerate(cards):
    x0 = PX + (i % 2) * (CW + 14)
    y0 = PY + (i // 2) * (CH + 14)
    add(f'<rect x="{x0}" y="{y0}" width="{CW}" height="{CH}" rx="12" fill="{PARCH}" '
        f'stroke="{EDGE}" stroke-width="2"/>')
    add(f'<rect x="{x0 + 12}" y="{y0 + 12}" width="{CW - 24}" height="170" rx="8" fill="#dfeadf"/>')
    add(f'<rect x="{x0 + 12}" y="{y0 + 150}" width="{CW - 24}" height="32" rx="8" fill="#a8c27e"/>')
    mx, gy = x0 + CW / 2, y0 + 160          # Mitte, Bodenlinie
    c = V[volk]
    if name == "Bergfried":
        add(f'<rect x="{mx - 28}" y="{gy - 112}" width="56" height="112" fill="{STONE}"/>')
        for k in range(4):
            add(f'<rect x="{mx - 34 + k * 19}" y="{gy - 126}" width="11" height="16" fill="{STONE}"/>')
        add(f'<rect x="{mx - 9}" y="{gy - 30}" width="18" height="30" rx="8" fill="{WOOD}"/>')
        add(f'<rect x="{mx - 6}" y="{gy - 84}" width="12" height="20" fill="{WOOD}"/>')
        add(f'<line x1="{mx}" y1="{gy - 126}" x2="{mx}" y2="{gy - 150}" stroke="{WOOD}" stroke-width="3"/>')
        add(f'<path d="M{mx},{gy - 150} L{mx + 26},{gy - 143} L{mx},{gy - 136} Z" fill="{c}"/>')
    elif name == "Baumhalle":
        add(f'<rect x="{mx - 10}" y="{gy - 86}" width="20" height="86" fill="#6b4a2e"/>')
        for dx, dy, rr in [(-34, -96, 30), (30, -100, 32), (0, -124, 34)]:
            add(f'<circle cx="{mx + dx}" cy="{gy + dy}" r="{rr}" fill="#5b7446"/>')
        add(f'<rect x="{mx - 46}" y="{gy - 34}" width="92" height="34" fill="#c9a877"/>')
        add(f'<path d="M{mx - 56},{gy - 34} L{mx},{gy - 66} L{mx + 56},{gy - 34} Z" fill="{c}"/>')
        add(f'<rect x="{mx - 8}" y="{gy - 22}" width="16" height="22" rx="7" fill="{WOOD}"/>')
    elif name == "Großes Kontor":
        add(f'<rect x="{mx - 62}" y="{gy - 56}" width="100" height="56" fill="#d2b98a"/>')
        add(f'<path d="M{mx - 72},{gy - 56} L{mx - 12},{gy - 104} L{mx + 48},{gy - 56} Z" '
            f'fill="{c}" stroke="{LINE}" stroke-width="2"/>')
        for k in range(3):
            add(f'<rect x="{mx - 52 + k * 32}" y="{gy - 40}" width="16" height="40" rx="7" fill="{WOOD}"/>')
        add(f'<line x1="{mx + 62}" y1="{gy}" x2="{mx + 62}" y2="{gy - 118}" stroke="{WOOD}" stroke-width="6"/>')
        add(f'<line x1="{mx + 62}" y1="{gy - 114}" x2="{mx + 18}" y2="{gy - 128}" stroke="{WOOD}" stroke-width="5"/>')
        add(f'<line x1="{mx + 22}" y1="{gy - 126}" x2="{mx + 22}" y2="{gy - 106}" stroke="{WOOD}" stroke-width="2"/>')
        add(f'<rect x="{mx + 14}" y="{gy - 106}" width="16" height="13" fill="{GOLD}"/>')
    else:  # Leuchtturm
        add(f'<path d="M{mx - 30},{gy} L{mx - 17},{gy - 110} L{mx + 17},{gy - 110} L{mx + 30},{gy} Z" '
            f'fill="#f4efe2"/>')
        add(f'<path d="M{mx - 26},{gy - 34} L{mx - 22},{gy - 64} L{mx + 22},{gy - 64} L{mx + 26},{gy - 34} Z" '
            f'fill="{c}"/>')
        add(f'<rect x="{mx - 24}" y="{gy - 118}" width="48" height="9" fill="{WOOD}"/>')
        add(f'<rect x="{mx - 13}" y="{gy - 140}" width="26" height="22" fill="{GOLD}"/>')
        add(f'<path d="M{mx - 19},{gy - 140} L{mx},{gy - 156} L{mx + 19},{gy - 140} Z" fill="{c}"/>')
        add(f'<path d="M{mx + 13},{gy - 134} L{mx + 70},{gy - 148} L{mx + 70},{gy - 112} Z" '
            f'fill="{GOLD}" opacity="0.35"/>')
    text(x0 + 16, y0 + 210, name, 17, True, "start")
    add(f'<circle cx="{x0 + CW - 26}" cy="{y0 + 204}" r="9" fill="{c}" stroke="{EDGE}" stroke-width="1.5"/>')
    text(x0 + 16, y0 + 230, volk, 13.5, False, "start", LINE)
    for k, s in enumerate(steps):
        text(x0 + 16, y0 + 258 + k * 22, "Stufe " + s, 13.5, False, "start")
    text(x0 + 16, y0 + 340, note, 12.5, False, "start", LINE)
    text(x0 + 16, y0 + 358, "Steht auf der Heimatinsel.", 12.5, False, "start", LINE)
add("</svg>")

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
target = os.path.join(root, "docs", "img", "inselvoelker_2_0_archipel.svg")
with open(target, "w", encoding="utf-8") as f:
    f.write("\n".join(out))
print(target)
