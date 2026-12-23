"""Lautheit der Musikstücke messen.

Je Datei in assets/music: integrierte Lautheit (EBU R128, LUFS), Lautheitsumfang (LRA), Spitze
(dBTP) über ffmpeg ebur128, dazu der Pegel der ersten und letzten 5 ms (Knackgefahr bei hartem
Start/Ende). Stand 23.12.2026: alle 14 Stücke -16,0 LUFS ±0,2, also kein Ausgleich im Spiel nötig.

Aufruf: python tools/music_loudness.py   (braucht ffmpeg im PATH und numpy)
"""
import os
import re
import subprocess

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MUSIC = os.path.join(ROOT, "assets", "music")


def ebur128(path):
    out = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-af", "ebur128=peak=true",
                          "-f", "null", "-"], capture_output=True, text=True, encoding="utf-8", errors="replace").stderr
    summary = out[out.rfind("Summary:"):]
    i = float(re.search(r"I:\s+(-?[\d.]+) LUFS", summary).group(1))
    lra = float(re.search(r"LRA:\s+(-?[\d.]+) LU", summary).group(1))
    tp = float(re.search(r"Peak:\s+(-?[\d.inf]+) dBFS", summary).group(1))
    return i, lra, tp


def edges(path):
    raw = subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-i", path, "-ac", "1", "-ar", "48000",
                          "-f", "f32le", "-"], capture_output=True).stdout
    x = np.frombuffer(raw, dtype=np.float32)
    n = 240
    def db(v):
        return 20 * np.log10(max(float(np.max(np.abs(v))), 1e-9))
    return db(x[:n]), db(x[-n:]), len(x) / 48000.0


def main():
    print("%-30s %7s %5s %6s %7s %7s %6s" % ("Datei", "LUFS", "LRA", "dBTP", "Start", "Ende", "Sek"))
    for f in sorted(os.listdir(MUSIC)):
        if not f.endswith(".ogg"):
            continue
        p = os.path.join(MUSIC, f)
        i, lra, tp = ebur128(p)
        s, e, sec = edges(p)
        print("%-30s %7.1f %5.1f %6.1f %7.1f %7.1f %6.0f" % (f[:-4], i, lra, tp, s, e, sec))


if __name__ == "__main__":
    main()
