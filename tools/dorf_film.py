"""Aufbau NEU: setzt die Beschriftung als Streifen UNTER den Mitschnitt aus tools/dorf_film.tscn und hängt die Liste
„Noch nicht spielbar“ an. Das Spielbild bleibt unberührt (kein Text über dem Bild).

Aufruf: python tools/dorf_film.py <ordner>/bild/f_%05d.jpg <ordner>/zeitleiste.json <ziel.mp4> [schrift.ttf]
Braucht ffmpeg im Pfad und Pillow.
"""
import json
import os
import subprocess
import sys
import tempfile

from PIL import Image, ImageDraw, ImageFont

STRIP = 120
BG = (36, 28, 20)
INK = (240, 228, 200)
GOLD = (214, 178, 106)
HERE = os.path.dirname(os.path.abspath(__file__))


def wrap(draw, text, font, width):
    lines, line = [], ""
    for word in text.split(" "):
        test = (line + " " + word).strip()
        if draw.textlength(test, font=font) <= width or not line:
            line = test
        else:
            lines.append(line)
            line = word
    if line:
        lines.append(line)
    return lines


def strip_png(path, text, w, font_path):
    img = Image.new("RGB", (w, STRIP), BG)
    draw = ImageDraw.Draw(img)
    draw.line([(0, 0), (w, 0)], fill=GOLD, width=2)
    size = 40
    while True:
        font = ImageFont.truetype(font_path, size)
        lines = wrap(draw, text, font, w - 120)
        if len(lines) <= 2 or size <= 26:
            break
        size -= 2
    pitch = int(size * 1.22)
    y = (STRIP - pitch * len(lines)) // 2 + 2
    for line in lines:
        draw.text(((w - draw.textlength(line, font=font)) / 2, y), line, font=font, fill=INK)
        y += pitch
    img.save(path)


def end_png(path, title, items, w, h, font_path):
    img = Image.new("RGB", (w, h), BG)
    draw = ImageDraw.Draw(img)
    big = ImageFont.truetype(font_path, 64)
    font = ImageFont.truetype(font_path, 40)
    draw.text(((w - draw.textlength(title, font=big)) / 2, 120), title, font=big, fill=GOLD)
    draw.line([(w * 0.3, 215), (w * 0.7, 215)], fill=GOLD, width=2)
    y = 270
    for item in items:
        draw.ellipse([230, y + 22, 242, y + 34], fill=GOLD)
        for line in wrap(draw, item, font, w - 520):
            draw.text((270, y), line, font=font, fill=INK)
            y += 50
        y += 24
    img.save(path)


def main():
    film, timeline, out = sys.argv[1:4]
    font_path = sys.argv[4] if len(sys.argv) > 4 else os.path.join(HERE, "..", "assets", "fonts", "Alegreya-Variable.ttf")
    texts = json.load(open(os.path.join(HERE, "dorf_film.json"), encoding="utf-8"))
    tl = json.load(open(timeline, encoding="utf-8"))
    probe = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height",
        "-of", "csv=p=0", film % 1], capture_output=True, text=True, check=True).stdout.strip().split(",")
    w, h = int(probe[0]), int(probe[1])
    marks = tl["marks"]
    work = tempfile.mkdtemp(prefix="dorf_film_")
    cmd = ["ffmpeg", "-y", "-v", "error", "-framerate", str(tl["fps"]), "-i", film]
    chain = "[0:v]pad=%d:%d:0:0:color=0x%02x%02x%02x[v0]" % ((w, h + STRIP) + BG)
    for k, (frame, text) in enumerate(marks):
        png = os.path.join(work, "s%02d.png" % k)
        strip_png(png, text, w, font_path)
        cmd += ["-i", png]
        last = (marks[k + 1][0] if k + 1 < len(marks) else tl["frames"] + 100000) - 1
        chain += ";[v%d][%d:v]overlay=0:%d:enable='between(n,%d,%d)'[v%d]" % (k, k + 1, h, frame, last, k + 1)
    end = os.path.join(work, "ende.png")
    end_png(end, texts["_ende"], texts["_fehlt"], w, h + STRIP, font_path)
    cmd += ["-loop", "1", "-framerate", str(tl["fps"]), "-t", "12", "-i", end]
    n = len(marks)
    chain += ";[v%d]setsar=1,format=yuv420p[a];[%d:v]setsar=1,format=yuv420p[b];[a][b]concat=n=2:v=1:a=0[out]" % (n, n + 1)
    script = os.path.join(work, "filter.txt")
    open(script, "w", encoding="utf-8").write(chain)
    cmd += ["-/filter_complex", script, "-map", "[out]", "-an", "-r", str(tl["fps"]), "-c:v", "libx264", "-preset", "medium",
        "-crf", "20", "-pix_fmt", "yuv420p", "-movflags", "+faststart", out]
    subprocess.run(cmd, check=True)
    print("fertig:", out)


if __name__ == "__main__":
    main()
