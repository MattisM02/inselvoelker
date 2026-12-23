"""Lautheit der Soundeffekte messen (Grundlage für Audio.TRIM_DB).

Je Datei in assets/sfx: K-gewichtet (ITU BS.1770, 48 kHz), lautestes 100-ms-Fenster in LUFS,
dazu der Wert nach dem Ausgleich aus scripts/autoload/audio.gd (TRIM_DB). Kurze Effekte
(Klick, Hammer) verfälscht das übliche 400-ms-Fenster; deshalb 100 ms.

Aufruf: python tools/sfx_loudness.py   (braucht ffmpeg im PATH und numpy)
"""
import os
import re
import subprocess
import sys

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX = os.path.join(ROOT, "assets", "sfx")
B1 = [1.53512485958697, -2.69169618940638, 1.19839281085285]
A1 = [1.0, -1.69065929318241, 0.73248077421585]
B2 = [1.0, -2.0, 1.0]
A2 = [1.0, -1.99004745483398, 0.99007225036621]


def biquad(b, a, x):
    try:
        from scipy.signal import lfilter
        return lfilter(b, a, x)
    except ImportError:
        y = np.zeros_like(x)
        x1 = x2 = y1 = y2 = 0.0
        for i, v in enumerate(x):
            o = b[0] * v + b[1] * x1 + b[2] * x2 - a[1] * y1 - a[2] * y2
            x2, x1, y2, y1 = x1, v, y1, o
            y[i] = o
        return y


def loudness(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", "48000", "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, dtype=np.float32).astype(np.float64)
    y = biquad(B2, A2, biquad(B1, A1, x))
    w = 4800
    if len(y) < w:
        y = np.pad(y, (0, w - len(y)))
    sq = np.convolve(y * y, np.ones(w) / w, mode="valid")
    return -0.691 + 10 * np.log10(sq.max() + 1e-12)


def trims():
    src = open(os.path.join(ROOT, "scripts", "autoload", "audio.gd"), encoding="utf-8").read()
    block = re.search(r"const TRIM_DB := \{(.*?)\}", src, re.S)
    return {k: float(v) for k, v in re.findall(r'"(\w+)":\s*(-?[0-9.]+)', block.group(1))} if block else {}


def main():
    t = trims()
    rows = []
    for f in sorted(os.listdir(SFX)):
        if f.endswith(".ogg"):
            n = f[:-4]
            lu = loudness(os.path.join(SFX, f))
            rows.append((n, lu, lu + t.get(n, 0.0)))
    for n, lu, eff in sorted(rows, key=lambda r: r[2]):
        print(f"{n:22s} {lu:6.1f}  mit Ausgleich {eff:6.1f}")


if __name__ == "__main__":
    sys.exit(main())
