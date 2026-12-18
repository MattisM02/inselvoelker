"""Zeichnet das Bild "Inselkarte + Zoom in ein Feld" fuer docs/inselvoelker_2_0.md.

Aufruf:  python tools/zwei_ebenen_2_0.py  ->  docs/img/inselvoelker_2_0_zwei_ebenen.svg
Nur Konzeptbild, kein Spielcode. Farben aus docs/stil.md.
"""
import math
import os

W, H = 1300, 800
S = 46
CX, CY = 300, 420
ZX, ZY, ZS = 900, 420, 250          # Zoom: Mitte und Kantenlaenge
SAND, PARCH, INK, EDGE, WOOD = "#cdb994", "#f1e4c6", "#1b120b", "#8a6a3f", "#3b2718"
PATH = "#b89868"
T = {"wald": "#5b7446", "huegel": "#b0705a", "weide": "#a8c27e", "acker": "#dbbd72",
     "gebirge": "#9b9a95", "bern": "#e0a63a", "fest": "#f1e4c6"}
V = {"berg": "#76132F", "wald": "#6C2A92", "liga": "#F6F1E3", "see": "#4A8CD2"}

out = []
add = out.append


def px(q, r):
    return CX + S * math.sqrt(3) * (q + r / 2), CY + S * 1.5 * r


def corner(x, y, s, i):
    a = math.radians(60 * i - 30)
    return x + s * math.cos(a), y + s * math.sin(a)


def hexagon(x, y, s, fill, stroke=SAND, sw=2):
    pts = " ".join(f"{corner(x, y, s, i)[0]:.1f},{corner(x, y, s, i)[1]:.1f}" for i in range(6))
    add(f'<polygon points="{pts}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>')


def house(x, y, col, s=9):
    pts = f"{x - s},{y + s} {x - s},{y - s * 0.2} {x},{y - s} {x + s},{y - s * 0.2} {x + s},{y + s}"
    add(f'<polygon points="{pts}" fill="{col}" stroke="{PARCH}" stroke-width="{max(2, s / 6):.1f}"/>')


def chip(x, y, n, r=13, fs=15):
    add(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{PARCH}"/>')
    add(f'<text x="{x}" y="{y + fs * 0.36}" text-anchor="middle" font-size="{fs}" '
        f'font-weight="700" fill="{"#a33a2a" if n in (6, 8) else INK}">{n}</text>')


def text(x, y, t, size=15, bold=False, anchor="middle", fill=INK):
    add(f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-size="{size}" '
        f'font-weight="{"700" if bold else "400"}" fill="{fill}">{t}</text>')


def tag(x, y, t, size=14):
    w = len(t) * size * 0.56 + 16
    add(f'<rect x="{x - w / 2:.0f}" y="{y - size - 3}" width="{w:.0f}" height="{size + 11}" rx="7" '
        f'fill="{PARCH}" stroke="{EDGE}" stroke-width="1.5"/>')
    text(x, y + 2, t, size, True)


add(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" '
    f'font-family="Segoe UI, Verdana, sans-serif">')
add(f'<rect width="{W}" height="{H}" fill="#e9dab8"/>')
text(30, 42, "Inselvölker 2.0 – zwei Ebenen", 26, True, "start")
text(CX, 92, "1 · Inselkarte: würfeln, Dörfer, Wege", 18, True, fill="#7a5a36")
text(ZX, 92, "2 · Feld-Ansicht: hineinzoomen und bauen", 18, True, fill="#7a5a36")

# ---------- Inselkarte ----------
add(f'<circle cx="{CX}" cy="{CY}" r="{S * 5.1}" fill="#74c2bb"/>')
ring1 = [(1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1)]
ring2 = [(2, -1), (2, -2), (1, -2), (0, -2), (-1, -1), (-2, 0), (-2, 1), (-2, 2), (-1, 2),
         (0, 2), (1, 1), (2, 0)]
land = {(0, 0): ("fest", None)}
for h, t, n in zip(ring1, ["bern", "gebirge", "bern", "wald", "bern", "acker"],
                   [10, 5, 4, 9, 11, 6]):
    land[h] = (t, n)
for h, t, n in zip(ring2, ["weide", "wald", "huegel", "acker", "gebirge", "weide", "huegel",
                           "wald", "acker", "weide", "huegel", "gebirge"],
                   [8, 3, 6, 12, 9, 5, 4, 10, 8, 3, 11, 2]):
    land[h] = (t, n)
for (q, r), (t, n) in land.items():
    x, y = px(q, r)
    hexagon(x, y, S, T[t])
    if n:
        chip(x, y, n)
    else:
        add(f'<circle cx="{x}" cy="{y}" r="16" fill="#cfae62"/>')
        add(f'<path d="M{x - 9},{y + 6} L{x - 9},{y - 6} L{x - 4},{y} L{x},{y - 8} L{x + 4},{y} '
            f'L{x + 9},{y - 6} L{x + 9},{y + 6} Z" fill="{WOOD}"/>')


def road(h, i, j, col):
    x, y = px(*h)
    (x1, y1), (x2, y2) = corner(x, y, S, i), corner(x, y, S, j)
    add(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{PARCH}" '
        f'stroke-width="9" stroke-linecap="round"/>')
    add(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{col}" '
        f'stroke-width="5" stroke-linecap="round"/>')


def village(h, i, col):
    x, y = px(*h)
    house(*corner(x, y, S, i), col, 10)


road((2, -1), 3, 4, V["berg"]); road((2, -1), 0, 5, V["see"])
road((-2, 1), 5, 0, V["wald"]); road((-1, 2), 1, 0, V["liga"])
village((2, -1), 3, V["berg"]); village((2, -1), 0, V["see"])
village((-2, 1), 5, V["wald"]); village((-1, 2), 1, V["liga"])
village((0, -2), 2, V["berg"]); village((1, 1), 4, V["see"])

# Markierung des gezoomten Felds und Zoom-Linien
fx, fy = px(2, -1)
hexagon(fx, fy, S + 3, "none", "#cfae62", 5)
for i_small, i_big in [(5, 5), (2, 2)]:
    x1, y1 = corner(fx, fy, S + 3, i_small)
    x2, y2 = corner(ZX, ZY, ZS, 4 if i_big == 5 else 3)
    add(f'<line x1="{x1:.0f}" y1="{y1:.0f}" x2="{x2:.0f}" y2="{y2:.0f}" stroke="#cfae62" '
        f'stroke-width="2.5" stroke-dasharray="8 7"/>')

tag(CX, CY + S * 5.1 + 34, "Mitte: Festplatz · gelb: Bernsteinfelder")

# ---------- Feld-Ansicht ----------
hexagon(ZX, ZY, ZS, T["weide"], SAND, 6)
chip(ZX, ZY - ZS * 0.80, 8, 24, 28)
for sx, sy in [(-60, -150), (95, -120), (150, 40), (-150, 60), (40, 165), (-20, -95)]:
    add(f'<ellipse cx="{ZX + sx}" cy="{ZY + sy}" rx="13" ry="9" fill="#f7f3e6"/>')
    add(f'<circle cx="{ZX + sx + 12}" cy="{ZY + sy - 3}" r="5" fill="#4a3a2c"/>')

plots = {i: corner(ZX, ZY, ZS * 0.58, i) for i in range(6)}
plots["m"] = (ZX, ZY)
vb = corner(ZX, ZY, ZS, 3)          # Dorf Bergvolk
vs = corner(ZX, ZY, ZS, 0)          # Dorf Seefahrerbund


def weg(p1, p2):
    add(f'<line x1="{p1[0]:.0f}" y1="{p1[1]:.0f}" x2="{p2[0]:.0f}" y2="{p2[1]:.0f}" '
        f'stroke="{PATH}" stroke-width="14" stroke-linecap="round"/>')
    add(f'<line x1="{p1[0]:.0f}" y1="{p1[1]:.0f}" x2="{p2[0]:.0f}" y2="{p2[1]:.0f}" '
        f'stroke="{PARCH}" stroke-width="3" stroke-dasharray="2 10" stroke-linecap="round"/>')


weg(vb, plots[3]); weg(plots[3], plots["m"]); weg(vs, plots[0])
for key, (x, y) in plots.items():
    own = {3: "berg", "m": "berg", 0: "see"}.get(key)
    if own:
        add(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="46" fill="#e6d5ae" stroke="{V[own]}" stroke-width="4"/>')
    else:
        add(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="46" fill="none" stroke="{PARCH}" '
            f'stroke-width="3" stroke-dasharray="7 7"/>')
        text(x, y + 5, "frei", 15, fill="#4a5a34")

x, y = plots[3]; house(x, y - 8, V["berg"], 17); text(x, y + 30, "Bauernhof ★★", 13, True)
x, y = plots["m"]; house(x, y - 8, V["berg"], 17); text(x, y + 30, "Weberei", 13, True)
x, y = plots[0]; house(x, y - 8, V["see"], 17); text(x, y + 30, "Bauernhof ★", 13, True)
house(vb[0], vb[1], V["berg"], 26); tag(vb[0] - 6, vb[1] + 58, "Dorf Bergvolk")
house(vs[0], vs[1], V["see"], 26); tag(vs[0] - 10, vs[1] - 40, "Dorf Seefahrerbund")
tag(ZX - 40, ZY + 78, "Weg zum Dorf", 13)

notes = [
    "Fällt die 8: Jeder Bauernhof hier liefert Wolle nach seiner Stufe (★ = 1, ★★ = 2).",
    "Die Weberei macht daraus in jedem eigenen Zug Tuch – neben dem Bauernhof 1 mehr.",
    "Der Platz vor dem eigenen Dorf ist reserviert, um die freien Plätze gibt es einen Wettlauf.",
]
for i, t in enumerate(notes):
    text(640, H - 70 + i * 23, t, 15, False, "start")
add("</svg>")

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
target = os.path.join(root, "docs", "img", "inselvoelker_2_0_zwei_ebenen.svg")
with open(target, "w", encoding="utf-8") as f:
    f.write("\n".join(out))
print(target)
