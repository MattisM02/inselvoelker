"""Brett bei Farbsehschwäche auswerten (Bilder von tools/farbschwaeche_shots.gd).

    python tools/farbschwaeche.py <ordner> [<ordner_vorher>]

Je Aufnahme <name>_voll.png / _leer.png / _symbole.png / .json:
- Simulation Rot-, Grün-, Blauschwäche (Machado, Oliveira, Fernandes 2009, Schweregrad 1.0, lineares RGB)
  als <name>_symbole_<art>.png,
- ΔE (CIE76, Lab D65) zwischen den vier Völkern je Figurenart (Straße, Siedlung, Stadt, Schiff): Figuren-
  pixel = Unterschied voll/leer im Umkreis der Figur, ohne Schattenpixel (nur dunkler, gleiche Farbart) und
  ohne fast graue Pixel (Steinsockel, Putz); Farbe je Volk = Median der Volksfläche (Pixel im Farbton der Volksfarbe),
- ΔE zwischen den Feldarten (Median der Stichproben je Feld, dann Median je Art),
- Zahlenchips: ΔE zwischen roter Schrift (6/8) und dunkler Schrift (übrige) und Kontrast zum Chip.
Ergebnis: <ordner>/messung.json und eine Markdown-Tabelle auf der Konsole; mit <ordner_vorher> dazu vorher → jetzt
und je Aufnahme eine Bildtafel tafel_<name>.png (oben vorher, unten jetzt; normal, Rot-, Grün-, Blauschwäche).
"""
import json
import sys
from itertools import combinations
from pathlib import Path

import numpy as np
from PIL import Image

CVD = {
    "normal": np.eye(3),
    "rot": np.array([[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]]),
    "gruen": np.array([[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.01182, 0.04294, 0.968881]]),
    "blau": np.array([[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602], [0.004733, 0.691367, 0.3039]]),
}
TERRAIN_DE = {"forest": "Wald", "pasture": "Weide", "fields": "Acker", "hills": "Lehm", "mountains": "Gebirge", "desert": "Wüste"}
KIND_DE = {"road": "Straße", "settlement": "Siedlung", "city": "Stadt", "ship": "Schiff", "bau": "Gebäude",
           "hafen": "Hafen", "posten": "Posten"}
PEOPLE_DE = {"handelsliga": "Handelsliga", "bergvolk": "Bergvolk", "waldlaeufer": "Waldläufer", "seefahrerbund": "Seefahrer"}


def to_lin(srgb):
    s = srgb.astype(np.float64)
    return np.where(s <= 0.04045, s / 12.92, ((s + 0.055) / 1.055) ** 2.4)


def to_srgb(lin):
    lin = np.clip(lin, 0, 1)
    return np.where(lin <= 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055)


def simulate(srgb, kind):
    """srgb: (..., 3) in 0..1 -> simuliertes sRGB."""
    return to_srgb(to_lin(srgb) @ CVD[kind].T)


M_XYZ = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
WHITE = np.array([0.95047, 1.0, 1.08883])


def lab(srgb):
    xyz = to_lin(srgb) @ M_XYZ.T / WHITE
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def load(p):
    return np.asarray(Image.open(p).convert("RGB"), dtype=np.float64) / 255.0


def seg_dist(px, a, b):
    a, b = np.asarray(a), np.asarray(b)
    ab = b - a
    t = np.clip(((px - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
    return np.linalg.norm(px - (a + t[:, None] * ab), axis=1)


def piece_pixels(full, bare, layout):
    """Liefert je (Art, Spieler) die Figurenpixel (N, 3) in sRGB."""
    diff = np.abs(full - bare).max(-1)
    ys, xs = np.nonzero(diff > 0.06)
    pts = np.stack([xs, ys], 1).astype(np.float64)
    f, b = full[ys, xs], bare[ys, xs]
    # Schatten: nur dunkler als vorher, Farbart fast gleich.
    ratio = (f + 1e-3) / (b + 1e-3)
    shadow = (ratio.max(1) < 1.0) & (ratio.max(1) - ratio.min(1) < 0.12)
    lab_f = lab(f)
    grey = np.hypot(lab_f[:, 1], lab_f[:, 2]) < 10
    keep = ~shadow & ~grey
    best = np.full(len(pts), np.inf)
    owner = np.full(len(pts), -1)
    for i, pc in enumerate(layout["pieces"]):
        d = seg_dist(pts, pc["a"], pc["b"])
        hit = (d < pc["r"]) & (d < best)
        best[hit] = d[hit]
        owner[hit] = i
    out = {}
    for i, pc in enumerate(layout["pieces"]):
        sel = (owner == i) & keep
        out.setdefault((pc["kind"], pc["player"]), []).append(f[sel])
    return {k: np.concatenate(v) for k, v in out.items()}


def scale_px(layout, k):
    """Lagen kommen in Godots Grundgröße (1280 × 720), die Bilder in echter Größe."""
    for pc in layout["pieces"]:
        pc["a"] = [v * k for v in pc["a"]]
        pc["b"] = [v * k for v in pc["b"]]
        pc["r"] *= k
    for hx in layout["hexes"]:
        hx["samples"] = [[v * k for v in p] for p in hx["samples"]]
        if "chip" in hx:
            hx["chip"] = [v * k for v in hx["chip"]]
            hx["chip_r"] *= k


def median_lab(pix, kind):
    return np.median(lab(simulate(pix, kind)), 0)


def people_part(pix, color):
    """Die Volksfläche (Dach, Fahne, Belag, Segel): Pixel im Farbton der Volksfarbe (±30°), davon die kräftigen
    (mindestens 60 % der Buntheit der kräftigsten); Holz, Stein und Putz fallen so heraus."""
    lb = lab(pix)
    ref = lab(np.array([int(color[i:i + 2], 16) for i in (0, 2, 4)]) / 255.0)
    hue = np.degrees(np.arctan2(lb[:, 2], lb[:, 1]))
    d = np.abs((hue - np.degrees(np.arctan2(ref[2], ref[1])) + 180) % 360 - 180)
    c = np.hypot(lb[:, 1], lb[:, 2])
    sel = (d < 30) & (c > 8)
    if sel.sum() < 20:
        return pix[c >= np.percentile(c, 60)]
    sel &= c >= 0.6 * np.percentile(c[sel], 90)
    return pix[sel]


def measure(folder: Path):
    res = {}
    for js in sorted(folder.glob("*.json")):
        if js.name == "messung.json":
            continue
        name = js.stem
        layout = json.loads(js.read_text(encoding="utf-8"))
        full, bare = load(folder / f"{name}_voll.png"), load(folder / f"{name}_leer.png")
        scale_px(layout, full.shape[1] / layout.get("visible", [1280, 720])[0])
        sym = load(folder / f"{name}_symbole.png")
        for k in ("rot", "gruen", "blau"):
            Image.fromarray((simulate(sym, k) * 255 + 0.5).astype(np.uint8)).save(folder / f"{name}_symbole_{k}.png")
        people = [p["people"] for p in layout["players"]]
        pix = piece_pixels(full, bare, layout)
        r = {"pieces": {}, "terrain": {}, "chips": {}}
        for kind in KIND_DE:
            have = [p for p in range(len(people)) if (kind, p) in pix and len(pix[(kind, p)]) >= 100]
            if len(have) < 2:
                continue
            for cv in CVD:
                meds = {p: median_lab(people_part(pix[(kind, p)], layout["players"][p]["color"]), cv) for p in have}
                for a, b in combinations(have, 2):
                    key = f"{KIND_DE[kind]} {PEOPLE_DE[people[a]]}–{PEOPLE_DE[people[b]]}"
                    r["pieces"].setdefault(key, {})[cv] = round(float(np.linalg.norm(meds[a] - meds[b])), 1)
        # Felder
        h, w = bare.shape[:2]
        groups = {}
        for hx in layout["hexes"]:
            s = np.array(hx["samples"])
            if len(s) == 0:
                continue
            s = s[(s[:, 0] >= 0) & (s[:, 0] < w) & (s[:, 1] >= 0) & (s[:, 1] < h)].astype(int)
            if len(s) < 20:
                continue
            groups.setdefault(hx["terrain"], []).append(bare[s[:, 1], s[:, 0]])
        for cv in CVD:
            meds = {t: np.median([np.median(lab(simulate(g, cv)), 0) for g in gs], 0) for t, gs in groups.items()}
            for a, b in combinations(sorted(meds), 2):
                key = f"{TERRAIN_DE.get(a, a)}–{TERRAIN_DE.get(b, b)}"
                r["terrain"].setdefault(key, {})[cv] = round(float(np.linalg.norm(meds[a] - meds[b])), 1)
        # Zahlenchips: Schrift = Pixel im Chip, die sich deutlich vom Pergament abheben.
        ink = {"rot": [], "dunkel": []}
        paper = []
        yy, xx = np.mgrid[0:h, 0:w]
        for hx in layout["hexes"]:
            if "chip" not in hx:
                continue
            cx, cy = hx["chip"]
            rr = hx["chip_r"] * 0.85
            x0, x1, y0, y1 = int(max(cx - rr, 0)), int(min(cx + rr + 1, w)), int(max(cy - rr, 0)), int(min(cy + rr + 1, h))
            if x1 <= x0 or y1 <= y0:
                continue
            m = (xx[y0:y1, x0:x1] - cx) ** 2 + (yy[y0:y1, x0:x1] - cy) ** 2 < rr * rr
            p = bare[y0:y1, x0:x1][m]
            L = lab(p)[:, 0]
            bright = p[L > np.percentile(L, 60)]
            paper.append(bright)
            dark = p[L < np.percentile(L, 12)]
            ink["rot" if hx["number"] in (6, 8) else "dunkel"].append(dark)
        if ink["rot"] and ink["dunkel"]:
            red, dk, pp = np.concatenate(ink["rot"]), np.concatenate(ink["dunkel"]), np.concatenate(paper)
            for cv in CVD:
                lr, ld, lp = median_lab(red, cv), median_lab(dk, cv), median_lab(pp, cv)
                r["chips"].setdefault("Rot (6/8)–dunkle Zahl", {})[cv] = round(float(np.linalg.norm(lr - ld)), 1)
                r["chips"].setdefault("Rot (6/8)–Chip", {})[cv] = round(float(np.linalg.norm(lr - lp)), 1)
                r["chips"].setdefault("dunkle Zahl–Chip", {})[cv] = round(float(np.linalg.norm(ld - lp)), 1)
        res[name] = r
    (folder / "messung.json").write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
    return res


def table(now, before=None):
    lines = []
    for name, r in now.items():
        lines.append(f"\n### {name}\n")
        cols = list(CVD)
        if before:
            lines.append("| Fall | " + " | ".join(f"{c} vorher → jetzt" for c in cols) + " |")
        else:
            lines.append("| Fall | " + " | ".join(cols) + " |")
        lines.append("|---" * (len(cols) + 1) + "|")
        for sect in ("pieces", "terrain", "chips"):
            for key, v in r[sect].items():
                if before and name in before and key in before[name][sect]:
                    b = before[name][sect][key]
                    cells = [f"{b.get(c, '–')} → {v.get(c, '–')}" for c in cols]
                else:
                    cells = [str(v.get(c, "–")) for c in cols]
                lines.append(f"| {key} | " + " | ".join(cells) + " |")
    return "\n".join(lines)


def sheet(now_dir: Path, before_dir: Path):
    """Je Aufnahme eine Tafel tafel_<name>.png im neuen Ordner: oben vorher, unten jetzt; normal, Rot, Grün, Blau."""
    for js in sorted(now_dir.glob("*.json")):
        name = js.stem
        if name == "messung" or not (before_dir / f"{name}_symbole.png").exists():
            continue
        layout = json.loads(js.read_text(encoding="utf-8"))
        rows = []
        for d in (before_dir, now_dir):
            img = Image.open(d / f"{name}_symbole.png").convert("RGB")
            k = img.width / layout.get("visible", [1280, 720])[0]
            pts = np.array([p for hx in layout["hexes"] for p in hx["samples"]]) * k
            x0, y0 = np.maximum(pts.min(0) - 60, 0).astype(int)
            x1, y1 = np.minimum(pts.max(0) + 60, [img.width, img.height]).astype(int)
            row = [img.crop((x0, y0, x1, y1))]
            for c in ("rot", "gruen", "blau"):
                row.append(Image.open(d / f"{name}_symbole_{c}.png").crop((x0, y0, x1, y1)))
            rows.append(row)
        w, h = rows[0][0].size
        out = Image.new("RGB", (w * 4 + 30, h * 2 + 10), (40, 30, 20))
        for r, row in enumerate(rows):
            for c, im in enumerate(row):
                out.paste(im.resize((w, h)), (c * (w + 10), r * (h + 10)))
        scale = min(1.0, 2400 / out.width)
        out.resize((int(out.width * scale), int(out.height * scale)), Image.LANCZOS).save(now_dir / f"tafel_{name}.png")


if __name__ == "__main__":
    now = measure(Path(sys.argv[1]))
    before = json.loads((Path(sys.argv[2]) / "messung.json").read_text(encoding="utf-8")) if len(sys.argv) > 2 else None
    if before:
        sheet(Path(sys.argv[1]), Path(sys.argv[2]))
    print(table(now, before))
