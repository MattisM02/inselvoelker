"""Nimmt die eingemalten dunklen Umrisse aus den Baumtexturen (docs/stil.md: keine schwarzen Umrisse).
Dunkelbraune und fast schwarze Stellen werden zum schattigen Grün ihrer Umgebung, Stämme (hell orangebraun) und
Laub bleiben Bildpunkt für Bildpunkt gleich.
    python tools/baum_umriss.py                       # überschreibt die drei Texturen in assets/models
    python tools/baum_umriss.py --out=<ordner>        # schreibt nur eine Probe
Einmal anwenden; ein zweiter Lauf ändert kaum noch etwas."""
import glob
import os
import sys

import numpy as np
from PIL import Image

# Textur -> (Rotanteil, ab dem Braun als Stamm gilt; Helligkeit, unter der auch Grün als Umriss gilt), je 0..255
BAEUME = {"prop_tanne_gross": (78, 42), "prop_tanne_klein": (92, 60), "prop_laubbaum": (112, 60)}
SCHATTEN = 0.74  # Helligkeit der Unterseiten gegenüber dem Laub daneben
WEITE = 14  # so weit (px) mischt sich das Grün der Umgebung
SAUM = 2.0  # weicher Übergang (px)


def weich(a, r):
    """Gaußsche Unschärfe über die Frequenzen (der Rand läuft gegenüber weiter)."""
    h, w = a.shape[:2]
    fy, fx = np.fft.fftfreq(h)[:, None], np.fft.rfftfreq(w)[None, :]
    kern = np.exp(-2.0 * (np.pi * r) ** 2 * (fx * fx + fy * fy))[..., None]
    return np.maximum(np.fft.irfft2(np.fft.rfft2(a, axes=(0, 1)) * kern, s=(h, w), axes=(0, 1)), 0.0)


def ohne_umriss(bild, stamm_rot, dunkel):
    a = np.asarray(bild.convert("RGB")).astype(np.float32)
    r, g = a[..., 0], a[..., 1]
    hell = a @ np.array([0.299, 0.587, 0.114], np.float32)
    umriss = ((r >= g * 0.85) & (r < stamm_rot)) | (hell < dunkel)
    laub = ((g > r * 1.15) & (hell >= dunkel)).astype(np.float32)[..., None]
    summe, gewicht = np.zeros_like(a), np.zeros_like(laub)
    for faktor, w in ((1, 1.0), (4, 1e-3), (12, 1e-6)):  # nahes Laub zählt, fernes nur, wo sonst nichts ist
        summe += w * weich(a * laub, WEITE * faktor)
        gewicht += w * weich(laub, WEITE * faktor)
    gruen = summe / np.maximum(gewicht, 1e-9) * SCHATTEN
    m = np.clip(weich(umriss.astype(np.float32)[..., None], SAUM) * 2.0, 0.0, 1.0)
    stamm = ((r >= g * 1.3) & (r >= stamm_rot))[..., None]
    m = np.where(stamm, 0.0, m)
    return Image.fromarray(np.clip(a * (1 - m) + gruen * m + 0.5, 0, 255).astype(np.uint8))


def main():
    ziel = next((x[6:] for x in sys.argv[1:] if x.startswith("--out=")), "")
    for name, werte in BAEUME.items():
        pfad = glob.glob(f"assets/models/{name}_tripo_material_*_albedo.png")[0]
        bild = ohne_umriss(Image.open(pfad), *werte)
        bild.save(os.path.join(ziel, name + ".png") if ziel else pfad, optimize=True)


if __name__ == "__main__":
    main()
