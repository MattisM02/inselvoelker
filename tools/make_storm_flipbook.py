"""Bildfolge (Flipbook) der Sturmwolke aus einem kurzen Video vor einfarbigem Grün.

Aufruf: python tools/make_storm_flipbook.py <video.mp4> [--frames 32] [--cols 8] [--width 256] [--start 0] [--end 0]
Schreibt assets/fx/sturm_wolke.png (Raster cols x rows) und assets/fx/sturm_wolke.json (Raster, Blitzbilder).
Freistellen: Grünanteil -> Transparenz mit weichem Rand, Grünstich an den Kanten entfernt.
"""
import argparse
import json
import os
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def probe_duration(video: str) -> float:
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of",
                          "default=noprint_wrappers=1:nokey=1", video], capture_output=True, text=True, check=True)
    return float(out.stdout.strip())


def key_green(rgb: np.ndarray) -> np.ndarray:
    f = rgb.astype(np.float32) / 255.0
    r, g, b = f[..., 0], f[..., 1], f[..., 2]
    green = g - np.maximum(r, b)  # wie stark Grün überwiegt
    alpha = 1.0 - np.clip((green - 0.08) / (0.30 - 0.08), 0.0, 1.0)
    # Halbtransparentes (Regenstriche, Ränder) kräftiger, damit der Regen auf dem Brett sichtbar bleibt
    alpha = 1.0 - (1.0 - alpha) ** 2.2
    # Grünstich entfernen
    g2 = np.minimum(g, np.maximum(r, b) * 1.02)
    out = np.dstack([r, g2, b, alpha])
    return (np.clip(out, 0, 1) * 255).astype(np.uint8)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("video")
    ap.add_argument("--frames", type=int, default=32)
    ap.add_argument("--cols", type=int, default=8)
    ap.add_argument("--width", type=int, default=256)
    ap.add_argument("--start", type=float, default=0.0)
    ap.add_argument("--end", type=float, default=0.0)
    ap.add_argument("--out", default=os.path.join(ROOT, "assets", "fx"))
    a = ap.parse_args()
    end = a.end if a.end > 0 else probe_duration(a.video)
    span = end - a.start
    tmp = tempfile.mkdtemp(prefix="sturm_frames_")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(a.start), "-t", str(span), "-i", a.video,
                    "-vf", "fps=%f" % (a.frames / span), "-frames:v", str(a.frames),
                    os.path.join(tmp, "f_%03d.png")], check=True)
    names = sorted(n for n in os.listdir(tmp) if n.endswith(".png"))[: a.frames]
    frames = [key_green(np.asarray(Image.open(os.path.join(tmp, n)).convert("RGB"))) for n in names]
    n = len(frames)
    if n == 0:
        sys.exit("keine Bilder")
    # gemeinsamer Ausschnitt aller Bilder (alles mit Deckkraft), etwas Rand
    mask = np.zeros(frames[0].shape[:2], bool)
    for fr in frames:
        mask |= fr[..., 3] > 20
    ys, xs = np.nonzero(mask)
    pad = 6
    y0, y1 = max(0, ys.min() - pad), min(mask.shape[0], ys.max() + pad)
    x0, x1 = max(0, xs.min() - pad), min(mask.shape[1], xs.max() + pad)
    fw = a.width
    fh = int(round(fw * (y1 - y0) / (x1 - x0) / 4.0)) * 4
    rows = (n + a.cols - 1) // a.cols
    atlas = Image.new("RGBA", (fw * a.cols, fh * rows), (0, 0, 0, 0))
    lum = []
    for i, fr in enumerate(frames):
        crop = fr[y0:y1, x0:x1]
        al = crop[..., 3].astype(np.float32) / 255.0
        l = (crop[..., :3].astype(np.float32).mean(axis=2) * al).sum() / max(1.0, al.sum())
        lum.append(float(l))
        im = Image.fromarray(crop, "RGBA").resize((fw, fh), Image.LANCZOS)
        atlas.paste(im, ((i % a.cols) * fw, (i // a.cols) * fh))
    os.makedirs(a.out, exist_ok=True)
    atlas.save(os.path.join(a.out, "sturm_wolke.png"))
    # Blitz: Bilder deutlich heller als der Durchschnitt (größte zusammenhängende Gruppe)
    # heller als die Nachbarn (die Wolke dunkelt im Lauf ein, daher lokal vergleichen)
    hot = [i for i, l in enumerate(lum) if i >= 2 and l > lum[i - 2] + 4.0 and l > float(np.median(lum[max(0, i - 4): i + 5])) + 4.0]
    bolt = [-1, -1]
    if hot:
        best = cur = [hot[0], hot[0]]
        for i in hot[1:]:
            cur = [cur[0], i] if i == cur[1] + 1 else [i, i]
            if cur[1] - cur[0] > best[1] - best[0]:
                best = cur
        bolt = best
    meta = {"cols": a.cols, "rows": rows, "frames": n, "bolt": bolt, "foot": 0.36,
            "source": os.path.basename(a.video)}
    with open(os.path.join(a.out, "sturm_wolke.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, indent=1)
    print("Flipbook:", n, "Bilder", fw, "x", fh, "Blitz", bolt, "Helligkeit", [round(x) for x in lum])


if __name__ == "__main__":
    main()
