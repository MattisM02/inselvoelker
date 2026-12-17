"""Steam-Erfolgssymbole und App-Symbol für Inselvölker.

Motive: store/achievements/quelle/<API_NAME>.png (Higgsfield, ein Low-Poly-Gegenstand auf cremefarbenem Grund).
Jedes Motiv wird freigestellt (Grundfarbe aus den Ecken), auf gleiche Größe gebracht und in denselben Rahmen
gesetzt: Holzrand mit Lichtkante oben links, warmer runder Lichtfleck dahinter. Gesperrte Fassung: grau, flacher.
Ausgabe: store/achievements/<API_NAME>.png und <API_NAME>_locked.png (256x256), Kontaktbogen, App-Symbol
(icon.png 512, assets/icon/inselvoelker.ico 16–256).

Aufruf: python tools/make_achievements.py
"""
import math
import pathlib

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont, ImageOps

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "store/achievements"
SRC = OUT / "quelle"
S = 1024  # Arbeitsgröße, am Ende auf 256 verkleinert

NAMES = ["FINISH_GAME", "FIRST_WIN", "TUTORIAL", "TUTORIAL_2", "WIN_HANDELSLIGA", "WIN_BERGVOLK",
         "WIN_WALDLAEUFER", "WIN_SEEFAHRERBUND", "ALL_PEOPLES", "FIRST_CITY", "ALL_CITIES", "LONGEST_ROAD",
         "ROAD_10", "LARGEST_ARMY", "TRADE_PLAYERS", "HARBOR_2", "ABILITY", "STORM", "MONOPOLY_BIG",
         "BIG_HARVEST", "BIG_BOARD", "FAST_WIN"]

WOOD_LIGHT = (176, 120, 76)
WOOD_DARK = (110, 70, 42)
FIELD_IN = (252, 240, 214)
FIELD_OUT = (226, 196, 150)


def cut_out(img: Image.Image) -> Image.Image:
    """Cremefarbenen Grund entfernen: Abstand zur Eckfarbe -> Deckkraft (weich), nur zusammenhängend vom Rand."""
    img = img.convert("RGB")
    w, h = img.size
    pts = [(4, 4), (w - 5, 4), (4, h - 5), (w - 5, h - 5), (w // 2, 4), (4, h // 2)]
    bg = tuple(sum(img.getpixel(p)[i] for p in pts) // len(pts) for i in range(3))
    diff = ImageChops.difference(img, Image.new("RGB", img.size, bg)).convert("L")
    # weicher Übergang: unter 26 durchsichtig, ab 56 voll (Schlagschatten des Quellgrunds fällt weg)
    soft = diff.point(lambda v: 0 if v < 26 else 255 if v > 56 else int((v - 26) * 255 / 30))
    # Nur Grund wegnehmen, der mit dem Rand verbunden ist (helle Flächen im Motiv bleiben deckend)
    flood = soft.point(lambda v: 255 if v > 40 else 0)
    for p in pts[:4]:
        if flood.getpixel(p) == 0:
            ImageDraw.floodfill(flood, p, 128)
    inside = flood.point(lambda v: 0 if v == 128 else 255)
    alpha = ImageChops.lighter(inside, soft)
    alpha = alpha.filter(ImageFilter.GaussianBlur(1.2))
    out = img.convert("RGBA")
    out.putalpha(alpha)
    return out


def frame_base() -> Image.Image:
    """Rahmen mit Feld, gleich für alle Symbole."""
    base = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    r = int(S * 0.16)
    # Holzrand: Verlauf hell oben links -> dunkel unten rechts
    grad = Image.new("RGB", (S, S))
    gp = grad.load()
    for y in range(S):
        for x in range(0, S, 4):
            k = (x + y) / (2 * S)
            c = tuple(int(WOOD_LIGHT[i] + (WOOD_DARK[i] - WOOD_LIGHT[i]) * k) for i in range(3))
            for dx in range(4):
                if x + dx < S:
                    gp[x + dx, y] = c
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, S - 1, S - 1), r, fill=255)
    base.paste(grad, (0, 0), m)
    # Fasen (Low-Poly-Kante): heller Streifen oben/links, dunkler unten/rechts
    d = ImageDraw.Draw(base)
    b = int(S * 0.075)
    d.rounded_rectangle((b // 3, b // 3, S - 1 - b // 3, S - 1 - b // 3), r - b // 3, outline=(206, 158, 110, 255), width=b // 5)
    # Feld
    inner = int(S * 0.085)
    fm = Image.new("L", (S, S), 0)
    ImageDraw.Draw(fm).rounded_rectangle((inner, inner, S - 1 - inner, S - 1 - inner), r - inner // 2, fill=255)
    field = Image.new("RGB", (S, S), FIELD_OUT)
    fp = field.load()
    cx, cy = S * 0.45, S * 0.42
    for y in range(0, S, 2):
        for x in range(0, S, 2):
            k = min(1.0, math.hypot(x - cx, y - cy) / (S * 0.62))
            c = tuple(int(FIELD_IN[i] + (FIELD_OUT[i] - FIELD_IN[i]) * k * k) for i in range(3))
            fp[x, y] = c
            if x + 1 < S:
                fp[x + 1, y] = c
            if y + 1 < S:
                fp[x, y + 1] = c
                if x + 1 < S:
                    fp[x + 1, y + 1] = c
    base.paste(field, (0, 0), fm)
    # Innenschatten oben links (Feld liegt tiefer als der Rand)
    sh = Image.new("L", (S, S), 0)
    ImageDraw.Draw(sh).rounded_rectangle((inner, inner, S - 1 - inner, S - 1 - inner), r - inner // 2, outline=255, width=int(S * 0.02))
    sh = ImageChops.multiply(sh.filter(ImageFilter.GaussianBlur(S * 0.012)), fm)
    shadow = Image.new("RGBA", (S, S), (90, 56, 30, 0))
    shadow.putalpha(sh.point(lambda v: int(v * 0.45)))
    base.alpha_composite(shadow)
    return base


def place_motif(base: Image.Image, motif: Image.Image, fill: float = 0.70) -> Image.Image:
    bbox = motif.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
    mo = motif.crop(bbox)
    box = S * fill
    sc = min(box / mo.width, box / mo.height)
    mo = mo.resize((max(1, round(mo.width * sc)), max(1, round(mo.height * sc))), Image.LANCZOS)
    out = base.copy()
    # weicher Bodenschatten unter dem Motiv
    a = mo.getchannel("A")
    sh = Image.new("L", (S, S), 0)
    px, py = (S - mo.width) // 2, (S - mo.height) // 2 + int(S * 0.015)
    sh.paste(a, (px + int(S * 0.02), py + int(S * 0.03)))
    sh = sh.filter(ImageFilter.GaussianBlur(S * 0.02))
    shadow = Image.new("RGBA", (S, S), (80, 50, 26, 0))
    shadow.putalpha(sh.point(lambda v: int(v * 0.35)))
    out.alpha_composite(shadow)
    out.alpha_composite(mo, (px, py))
    return out


def locked(img: Image.Image) -> Image.Image:
    rgb = img.convert("RGB")
    g = ImageOps.grayscale(rgb)
    g = g.point(lambda v: int(70 + v * 0.45))  # flacher und dunkler
    out = Image.merge("RGB", (g, g, g.point(lambda v: min(255, v + 4))))
    res = out.convert("RGBA")
    res.putalpha(img.getchannel("A"))
    return res


def finish(img: Image.Image, size: int = 256) -> Image.Image:
    """Auf Endgröße; Ecken außerhalb des Rahmens bekommen die dunkle Holzfarbe (Steam zeigt kein Alpha)."""
    small = img.resize((size, size), Image.LANCZOS)
    bg = Image.new("RGBA", small.size, (58, 40, 28, 255))
    bg.alpha_composite(small)
    return bg.convert("RGB")


def contact_sheet(items) -> None:
    font = ImageFont.truetype(str(ROOT / "assets/fonts/Alegreya-Variable.ttf"), 16)
    cols = 8
    cw, ch = 280, 300
    rows = (len(items) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cw, rows * ch), (40, 30, 22))
    d = ImageDraw.Draw(sheet)
    for i, (name, im) in enumerate(items):
        x, y = (i % cols) * cw, (i // cols) * ch
        sheet.paste(im, (x + 12, y + 12))
        d.text((x + 12, y + 274), name, font=font, fill=(240, 226, 196))
    sheet.save(OUT / "kontaktbogen.png")


def make_icon(base: Image.Image) -> None:
    src = SRC / "APP_ICON.jpg"
    if not src.exists():
        return
    icon = place_motif(base, cut_out(Image.open(src)), 0.80)
    big = icon.resize((512, 512), Image.LANCZOS)
    big.save(ROOT / "icon.png")
    (ROOT / "assets/icon").mkdir(parents=True, exist_ok=True)
    big.save(ROOT / "assets/icon/inselvoelker.ico", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    big.resize((256, 256), Image.LANCZOS).save(OUT / "app_icon_256.png")


def main() -> None:
    base = frame_base()
    items = []
    for n in NAMES:
        src = SRC / f"{n}.jpg"
        img = place_motif(base, cut_out(Image.open(src)))
        on = finish(img)
        off = finish(locked(img))
        on.save(OUT / f"{n}.png")
        off.save(OUT / f"{n}_locked.png")
        items += [(n, on), (n + " (gesperrt)", off)]
    contact_sheet(items)
    make_icon(base)


if __name__ == "__main__":
    main()
