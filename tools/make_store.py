"""Steam-Store-Grafiken für Inselvölker erzeugen (Logo, Kapseln, Hintergründe, Kontaktbogen).

Logo: Titelschrift des Spiels (assets/fonts/InselTitel-Bold.ttf) als warm getöntes, geschnitztes Holzschild
ohne schwarze Kontur: helle Vorderseite, braune Seitenfläche (Low-Poly-Tiefe), weicher Schatten; darunter
eine Reihe kleiner Sechsecke in den Rohstofffarben.
Schlüsselbilder: store/quelle/keyart_*.png (Higgsfield, nach Spielszenen, siehe store/LIESMICH.md).

Aufruf: python tools/make_store.py
"""
import pathlib

from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops

ROOT = pathlib.Path(__file__).resolve().parent.parent
STORE = ROOT / "store"
SRC = STORE / "quelle"
FONT = ROOT / "assets/fonts/InselTitel-Bold.ttf"

FACE_TOP = (250, 238, 211)
FACE_BOTTOM = (236, 205, 150)
SIDE = (122, 78, 48)
SIDE_DARK = (92, 56, 34)
SHADOW = (60, 36, 20)
HEX_COLORS = [(92, 140, 78), (226, 186, 92), (150, 192, 110), (196, 110, 72), (150, 150, 146)]

TITLES = {"de": "Inselvölker", "en": "Island Peoples"}
## Zweizeilig für Hochformate (Kapseln 748x896, 600x900).
TITLES_STACKED = {"de": "Insel\nVölker", "en": "Island\nPeoples"}


def _text_mask(text: str, size: int) -> Image.Image:
    """Maske des Textes; mehrere Zeilen (\\n) werden zentriert untereinander gesetzt."""
    font = ImageFont.truetype(str(FONT), size)
    lines = []
    for line in text.split("\n"):
        l, t, r, b = font.getbbox(line)
        m = Image.new("L", (r - l + 4, b - t + 4), 0)
        ImageDraw.Draw(m).text((2 - l, 2 - t), line, font=font, fill=255)
        lines.append(m)
    gap = int(size * 0.12)
    w = max(m.width for m in lines)
    h = sum(m.height for m in lines) + gap * (len(lines) - 1)
    out = Image.new("L", (w, h), 0)
    y = 0
    for m in lines:
        out.paste(m, ((w - m.width) // 2, y))
        y += m.height + gap
    return out


def _vgrad(w: int, h: int, top, bottom) -> Image.Image:
    g = Image.new("RGB", (1, h))
    for y in range(h):
        k = y / max(1, h - 1)
        g.putpixel((0, y), tuple(int(top[i] + (bottom[i] - top[i]) * k) for i in range(3)))
    return g.resize((w, h))


def _hexagon(cx, cy, r):
    import math
    return [(cx + r * math.cos(math.radians(60 * i + 30)), cy + r * math.sin(math.radians(60 * i + 30))) for i in range(6)]


def make_logo(lang: str, width: int = 2400, stacked: bool = False) -> Image.Image:
    """Transparentes Logo, Breite width (Höhe ergibt sich); stacked = zweizeilig."""
    size = 400
    mask = _text_mask((TITLES_STACKED if stacked else TITLES)[lang], size)
    depth = int(size * 0.07)
    pad = int(size * 0.22)
    hex_r = int(size * 0.14)
    hex_gap = int(hex_r * 2.25)
    hex_h = hex_r * 3
    W = mask.width + 2 * pad
    H = mask.height + depth + 2 * pad + hex_h
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ox, oy = pad, pad
    # Schatten (weich, warm, leicht versetzt)
    sh = Image.new("L", (W, H), 0)
    for d in range(depth + int(size * 0.05)):
        sh.paste(mask, (ox + d // 3, oy + d), mask)
    sh = sh.filter(ImageFilter.GaussianBlur(size * 0.045))
    shadow = Image.new("RGBA", (W, H), SHADOW + (0,))
    shadow.putalpha(sh.point(lambda v: int(v * 0.55)))
    canvas = Image.alpha_composite(canvas, shadow)
    # Seitenfläche (Holz): Schichten von unten nach oben
    for d in range(depth, 0, -1):
        k = d / depth
        col = tuple(int(SIDE[i] + (SIDE_DARK[i] - SIDE[i]) * k) for i in range(3))
        layer = Image.new("RGBA", mask.size, col + (255,))
        canvas.paste(layer, (ox, oy + d), mask)
    # Vorderseite mit Verlauf und heller Oberkante (Facette)
    face = _vgrad(mask.width, mask.height, FACE_TOP, FACE_BOTTOM).convert("RGBA")
    canvas.paste(face, (ox, oy), mask)
    inner = mask.filter(ImageFilter.MinFilter(9))
    edge = ImageChops.subtract(mask, inner)
    top_edge = ImageChops.subtract(edge, ImageChops.offset(mask, 0, -6).filter(ImageFilter.MinFilter(3)))
    hl = Image.new("RGBA", mask.size, (255, 250, 236, 255))
    canvas.paste(hl, (ox, oy), top_edge.point(lambda v: int(v * 0.6)))
    # Sechseck-Reihe in Rohstofffarben
    d = ImageDraw.Draw(canvas)
    cy = oy + mask.height + depth + int(hex_h * 0.55)
    cx0 = W / 2 - hex_gap * 2
    for i, c in enumerate(HEX_COLORS):
        cx = cx0 + i * hex_gap
        d.polygon(_hexagon(cx, cy + hex_r * 0.28, hex_r), fill=SIDE_DARK)
        d.polygon(_hexagon(cx, cy, hex_r), fill=c)
        d.polygon(_hexagon(cx, cy - hex_r * 0.12, hex_r * 0.55), fill=tuple(min(255, v + 22) for v in c))
    canvas = canvas.crop(canvas.getbbox())
    h = round(canvas.height * width / canvas.width)
    return canvas.resize((width, h), Image.LANCZOS)


def cover(img: Image.Image, w: int, h: int, fx: float = 0.5, fy: float = 0.5) -> Image.Image:
    """Bild auf w x h zuschneiden (füllend); fx/fy = Lage des Ausschnitts (0 links/oben, 1 rechts/unten)."""
    s = max(w / img.width, h / img.height)
    r = img.resize((round(img.width * s), round(img.height * s)), Image.LANCZOS)
    x = round((r.width - w) * fx)
    y = round((r.height - h) * fy)
    return r.crop((x, y, x + w, y + h))


def place_logo(base: Image.Image, logo: Image.Image, cx: float, cy: float, wfrac: float) -> Image.Image:
    lw = round(base.width * wfrac)
    lg = logo.resize((lw, round(logo.height * lw / logo.width)), Image.LANCZOS)
    out = base.convert("RGBA")
    out.alpha_composite(lg, (round(base.width * cx - lg.width / 2), round(base.height * cy - lg.height / 2)))
    return out.convert("RGB")


def vignette_top(img: Image.Image, strength: float = 0.35, frac: float = 0.45) -> Image.Image:
    """Warmer Schleier oben, damit das Logo ruhig steht."""
    w, h = img.size
    m = Image.new("L", (1, h))
    for y in range(h):
        k = max(0.0, 1 - y / (h * frac))
        m.putpixel((0, y), int(255 * strength * k * k))
    m = m.resize((w, h))
    veil = Image.new("RGB", (w, h), (70, 44, 28))
    return Image.composite(veil, img, m)


def main() -> None:
    wide = Image.open(SRC / "keyart_21x9.jpg").convert("RGB")
    std = Image.open(SRC / "keyart_16x9.jpg").convert("RGB")
    tall = Image.open(SRC / "keyart_2x3.jpg").convert("RGB")
    logos = {lang: make_logo(lang) for lang in TITLES}
    tall_logos = {lang: make_logo(lang, 1600, stacked=True) for lang in TITLES}
    for lang, lg in logos.items():
        lg.save(STORE / f"logo_{'inselvoelker' if lang == 'de' else 'island_peoples'}.png")
    sheet = []
    for lang, lg in logos.items():
        out = STORE / lang
        out.mkdir(parents=True, exist_ok=True)
        items = {
            "header_capsule_920x430.png": place_logo(vignette_top(cover(std, 920, 430, 0.5, 0.6)), lg, 0.5, 0.24, 0.78),
            "small_capsule_462x174.png": place_logo(vignette_top(cover(std, 462, 174, 0.5, 0.55), 0.5, 0.9), lg, 0.5, 0.5, 0.9),
            "main_capsule_1232x706.png": place_logo(vignette_top(cover(std, 1232, 706, 0.5, 0.6)), lg, 0.5, 0.2, 0.66),
            "vertical_capsule_748x896.png": place_logo(vignette_top(cover(tall, 748, 896, 0.5, 0.6)), tall_logos[lang], 0.5, 0.215, 0.72),
            "library_capsule_600x900.png": place_logo(vignette_top(cover(tall, 600, 900, 0.5, 0.65)), tall_logos[lang], 0.5, 0.2, 0.78),
        }
        logo_canvas = Image.new("RGBA", (1280, 720), (0, 0, 0, 0))
        lw = 1180
        l2 = lg.resize((lw, round(lg.height * lw / lg.width)), Image.LANCZOS)
        logo_canvas.alpha_composite(l2, ((1280 - lw) // 2, (720 - l2.height) // 2))
        items["library_logo_1280x720.png"] = logo_canvas
        for name, im in items.items():
            im.save(out / name)
            sheet.append((f"{lang}/{name}", im))
    hero = cover(wide, 3840, 1240, 0.5, 0.7)
    hero.save(STORE / "library_hero_3840x1240.png")
    bg = cover(std, 1438, 810, 0.5, 0.5).filter(ImageFilter.GaussianBlur(6))
    bg = Image.blend(bg, Image.new("RGB", bg.size, (40, 60, 64)), 0.45)
    bg.save(STORE / "page_background_1438x810.png")
    sheet += [("library_hero_3840x1240.png", hero), ("page_background_1438x810.png", bg)]
    for shot in sorted((STORE / "screenshots").glob("*.png")):
        sheet.append((f"screenshots/{shot.name}", Image.open(shot).convert("RGB")))
    contact_sheet(sheet)


def contact_sheet(items) -> None:
    font = ImageFont.truetype(str(ROOT / "assets/fonts/Alegreya-Variable.ttf"), 22)
    cell_w, cell_h, cols = 620, 420, 4
    rows = (len(items) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (58, 42, 30))
    checker = Image.new("RGB", (16, 16), (90, 70, 55))
    ImageDraw.Draw(checker).rectangle((0, 0, 7, 7), fill=(110, 88, 70))
    ImageDraw.Draw(checker).rectangle((8, 8, 15, 15), fill=(110, 88, 70))
    d = ImageDraw.Draw(sheet)
    for i, (name, im) in enumerate(items):
        x, y = (i % cols) * cell_w, (i // cols) * cell_h
        s = min((cell_w - 30) / im.width, (cell_h - 60) / im.height)
        t = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
        px, py = x + (cell_w - t.width) // 2, y + 12
        if t.mode == "RGBA":
            bgc = Image.new("RGB", t.size)
            for cx in range(0, t.width, 16):
                for cy in range(0, t.height, 16):
                    bgc.paste(checker, (cx, cy))
            bgc.paste(t, (0, 0), t)
            t = bgc
        sheet.paste(t, (px, py))
        d.text((x + 15, y + cell_h - 40), name, font=font, fill=(240, 226, 196))
    sheet.save(STORE / "kontaktbogen.png")


if __name__ == "__main__":
    main()
