"""Storyboard-Tafel für neue Musikstücke (ohne Credits): python tools/musik_storyboard.py
Schreibt entwuerfe/crs_2212/musik/storyboard.png. Farben aus docs/stil.md."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "entwuerfe/crs_2212/musik/storyboard.png"
WOOD_D, WOOD, WOOD_L = "#24170f", "#3b2718", "#5a3d26"
RIM, PARCH, PARCH_M, GOLD, INK, OK = "#8a6a3f", "#f1e4c6", "#cdb991", "#cfae62", "#1b120b", "#97b980"
BRASS = "#b08d4a"
MOOD_COL = {"Menü / Lobby": "#62bab5", "Aufbau": "#a8c27e", "Mittelspiel": "#dbbd72", "Endspiel": "#b0705a"}
TITLE = ImageFont.truetype(str(ROOT / "assets/fonts/InselTitel-Bold.ttf"), 64)
F = lambda s: ImageFont.truetype(str(ROOT / "assets/fonts/Alegreya-Variable.ttf"), s)
SHOTS = ROOT / "store/screenshots"

PIECES = [
	("Sternennacht am Hafen", "Menü / Lobby", "01_insel_hafen.png@0.5,0.5,1.0", ["Harfe", "Glockenspiel", "weiche Streicher"], "sehr ruhig", 1),
	("Morgennebel", "Aufbau", "02_spielbrett.png@0.5,0.5,1.0", ["Holzflöte", "Harfe"], "ruhig", 2),
	("Fischerboote", "Aufbau", "07_voelkerwahl.png@0.5,0.5,1.0", ["Laute", "Fidel", "leise Schellen"], "heiter", 3),
	("Markttag", "Mittelspiel", "03_ertrag.png@0.5,0.5,1.0", ["Blockflöte", "Drehleier", "Rahmentrommel"], "lebhaft", 4),
	("Regen auf dem Strohdach", "Mittelspiel", "06_sturm.png@0.5,0.55,2.0", ["Laute solo", "Cello"], "nachdenklich", 2),
	("Wettstreit der Völker", "Endspiel", "04_laengster_handelsweg.png@0.5,0.5,1.0", ["Rahmentrommel", "Cello", "Horn"], "spannend", 5),
]
NOW = {"Menü / Lobby": 2, "Aufbau": 2, "Mittelspiel": 3, "Endspiel": 1}

W, H = 1920, 1080
img = Image.new("RGB", (W, H), WOOD_D)
d = ImageDraw.Draw(img)
d.rounded_rectangle((18, 18, W - 18, H - 18), 26, fill=WOOD, outline=BRASS, width=4)
for x, y in [(34, 34), (W - 34, 34), (34, H - 34), (W - 34, H - 34)]:
	d.ellipse((x - 8, y - 8, x + 8, y + 8), fill=BRASS)
d.text((W // 2, 82), "Musik: sechs neue Stücke", font=TITLE, fill=PARCH, anchor="mm")
d.text((W // 2, 140), "warm, mittelalterlich, ohne Gesang · je 2:30 · laufen zufällig im Wechsel mit Pausen", font=F(30), fill=PARCH_M, anchor="mm")

CW, CH, GAP = 580, 370, 30
x0 = (W - 3 * CW - 2 * GAP) // 2
for i, (name, mood, shot, instr, feel, energy) in enumerate(PIECES):
	cx, cy = x0 + (i % 3) * (CW + GAP), 178 + (i // 3) * (CH + GAP)
	sh = Image.new("RGBA", (CW + 30, CH + 30), (0, 0, 0, 0))
	ImageDraw.Draw(sh).rounded_rectangle((15, 20, CW + 15, CH + 20), 20, fill=(20, 12, 6, 150))
	img.paste(sh.filter(ImageFilter.GaussianBlur(8)), (cx - 15, cy - 15), sh.filter(ImageFilter.GaussianBlur(8)))
	d.rounded_rectangle((cx, cy, cx + CW, cy + CH), 20, fill=PARCH, outline=RIM, width=3)
	# Brett-Ausschnitt: wo das Stück läuft
	fn, spec = shot.split("@")
	fx, fy, zoom = (float(v) for v in spec.split(","))
	pic = Image.open(SHOTS / fn).convert("RGB")
	tw, th = CW - 28, 180
	r = max(tw / pic.width, th / pic.height) * zoom
	pic = pic.resize((int(pic.width * r) + 1, int(pic.height * r) + 1), Image.LANCZOS)
	ox, oy = int((pic.width - tw) * fx), int((pic.height - th) * fy)
	pic = pic.crop((ox, oy, ox + tw, oy + th))
	mask = Image.new("L", (tw, th), 0)
	ImageDraw.Draw(mask).rounded_rectangle((0, 0, tw, th), 14, fill=255)
	img.paste(pic, (cx + 14, cy + 14), mask)
	col = MOOD_COL[mood]
	tag = F(24)
	tl = d.textlength(mood, font=tag)
	d.rounded_rectangle((cx + 26, cy + 26, cx + 50 + tl, cy + 62), 18, fill=col, outline=INK, width=2)
	d.text((cx + 38 + tl / 2, cy + 44), mood, font=tag, fill=INK, anchor="mm")
	d.text((cx + 24, cy + 218), name, font=F(38), fill=INK, anchor="lm")
	d.text((cx + 24, cy + 262), " · ".join(instr), font=F(27), fill=WOOD_L, anchor="lm")
	d.text((cx + 24, cy + 308), feel, font=F(27), fill=WOOD, anchor="lm")
	# Schwung: fünf Punkte
	for k in range(5):
		px = cx + CW - 170 + k * 30
		d.ellipse((px, cy + 297, px + 22, cy + 319), fill=col if k < energy else PARCH_M, outline=INK, width=2)
	d.text((cx + CW - 24, cy + 344), "2:30", font=F(24), fill=WOOD_L, anchor="rm")

# Leiste unten: Stücke je Phase heute -> danach
y = 1012
d.text((x0, y), "Stücke je Phase:", font=F(30), fill=PARCH, anchor="lm")
xx = x0 + 230
for mood, now in NOW.items():
	new = now + sum(1 for p in PIECES if p[1] == mood)
	txt = f"{mood}  {now} → {new}"
	tl = d.textlength(txt, font=F(28))
	d.rounded_rectangle((xx, y - 22, xx + tl + 60, y + 22), 20, fill=WOOD_L, outline=MOOD_COL[mood], width=3)
	d.ellipse((xx + 14, y - 9, xx + 32, y + 9), fill=MOOD_COL[mood])
	d.text((xx + 44, y), txt, font=F(28), fill=PARCH, anchor="lm")
	xx += tl + 90

OUT.parent.mkdir(parents=True, exist_ok=True)
img.save(OUT)
print(OUT)
