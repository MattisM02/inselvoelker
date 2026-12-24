"""Aufbau NEU: baut aus dem Mitschnitt von tools/dorf_kamera_film.tscn den Film der Kamerafahrten.
Die Beschriftung steht als eigener Streifen UNTER dem Spielbild (nie über der gezeigten Stelle).
Legt daneben die vorgemerkten Standbilder ab (ebenfalls mit Streifen).

Aufruf: python tools/dorf_kamera_film.py <ordner mit bild/ und zeitleiste.json> <zielordner>
Braucht ffmpeg im Pfad und Pillow.
"""
import json
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

STRIP = 110
BG = (36, 28, 20)
INK = (240, 228, 200)
GOLD = (214, 178, 106)
HERE = os.path.dirname(os.path.abspath(__file__))


def strip(text, w, font):
    img = Image.new("RGB", (w, STRIP), BG)
    draw = ImageDraw.Draw(img)
    draw.line([(0, 0), (w, 0)], fill=GOLD, width=2)
    box = draw.textbbox((0, 0), text, font=font)
    draw.text(((w - (box[2] - box[0])) / 2, (STRIP - (box[3] - box[1])) / 2 - box[1]), text, font=font, fill=INK)
    return img


def main():
    src, out = sys.argv[1:3]
    tl = json.load(open(os.path.join(src, "zeitleiste.json"), encoding="utf-8"))
    os.makedirs(out, exist_ok=True)
    font = ImageFont.truetype(os.path.join(HERE, "..", "assets", "fonts", "Alegreya-Variable.ttf"), 38)
    marks = tl["marks"]
    stills = {int(n): name for n, name in tl.get("stills", [])}
    first = Image.open(os.path.join(src, "bild", "f_00001.jpg"))
    w, h = first.size
    w -= w % 2
    total = h + STRIP + (h + STRIP) % 2
    ff = subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (w, total),
                           "-r", str(tl["fps"]), "-i", "-", "-an", "-c:v", "libx264", "-preset", "medium", "-crf", "20",
                           "-pix_fmt", "yuv420p", "-movflags", "+faststart", os.path.join(out, "kamerafahrten.mp4")],
                          stdin=subprocess.PIPE)
    text, band, at = None, None, 0
    for n in range(1, int(tl["frames"]) + 1):
        while at < len(marks) and int(marks[at][0]) <= n:
            text = marks[at][1]
            band = strip(text, w, font)
            at += 1
        frame = Image.new("RGB", (w, total), BG)
        frame.paste(Image.open(os.path.join(src, "bild", "f_%05d.jpg" % n)).convert("RGB").crop((0, 0, w, h)), (0, 0))
        if band is not None:
            frame.paste(band, (0, h))
        ff.stdin.write(frame.tobytes())
        if n in stills:
            frame.save(os.path.join(out, stills[n] + ".jpg"), quality=90)
    ff.stdin.close()
    if ff.wait() != 0:
        sys.exit("ffmpeg ist gescheitert")
    print("kamerafahrten.mp4: %d Bilder, %d Standbilder" % (tl["frames"], len(stills)))


if __name__ == "__main__":
    main()
