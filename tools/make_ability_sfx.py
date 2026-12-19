"""Mischt die vier Töne der Volksfähigkeiten (assets/sfx/ability_<id>.ogg) ohne Generierung und ohne Downloads.

Bausteine: selbst berechnete Holz-, Glocken- und Horntöne (D-Dur wie die Musik) plus Klänge, die schon in
assets/sfx liegen (Herkunft: assets/sfx/LICENSES.md). Gleicher Startwert, also immer dasselbe Ergebnis.
Aufruf im Projektordner: python tools/make_ability_sfx.py   (braucht numpy und ffmpeg)
"""
import os
import subprocess

import numpy as np

SR = 44100
SFX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx")
# Lauteste 125 ms (A-bewertet) und höchste Spitze: wie die übrigen Ereignistöne (steal -25, build_* -28, bonus -27).
TARGET_DBA = -26.0
PEAK_DB = -6.0
rng = np.random.default_rng(1912)


def load(name):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(SFX, name + ".ogg"), "-ac", "1", "-ar", str(SR),
                          "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(float)
    return x / np.abs(x).max()


def band(x, lo, hi):
    """Weicher Bandpass im Spektrum (Flanken 2. Ordnung)."""
    pad = np.r_[x, np.zeros(SR // 4)]
    f = np.fft.rfftfreq(len(pad), 1 / SR) + 1e-9
    g = 1 / np.sqrt(1 + (f / hi) ** 4) / np.sqrt(1 + (lo / f) ** 4)
    return np.fft.irfft(np.fft.rfft(pad) * g, len(pad))


def pitch(x, k):
    """Tonhöhe und Tempo mal k."""
    return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)


def modal(freq, partials, sec):
    """Angeschlagener Klangkörper: (Vielfaches, Stärke, Abklingzeit) je Teilton, weicher Anschlag (4 ms)."""
    t = np.arange(int(sec * SR)) / SR
    x = sum(a * np.sin(2 * np.pi * freq * m * t) * np.exp(-t / d) for m, a, d in partials)
    return x * np.minimum(t / 0.004, 1)


def marimba(f, sec=0.7):
    return modal(f, [(1, 1, 0.2), (3.93, 0.16, 0.05), (9.2, 0.04, 0.015)], sec)


def bell(f, sec=0.9):
    return modal(f, [(1, 1, 0.3), (2.0, 0.35, 0.2), (2.76, 0.18, 0.12), (5.4, 0.05, 0.05)], sec)


def horn(f, sec):
    """Fernes, gedämpftes Horn: wenige Obertöne, weich ein- und ausgeblendet."""
    t = np.arange(int(sec * SR)) / SR
    vib = 0.0025 * np.sin(2 * np.pi * 4.5 * t) * np.minimum(t / 0.4, 1)
    ph = 2 * np.pi * np.cumsum(f * (1 + vib)) / SR
    x = sum(a * np.sin(n * ph) for n, a in [(1, 1), (2, 0.5), (3, 0.22), (4, 0.08)])
    return x * np.sin(np.pi * np.clip(t / sec, 0, 1)) ** 1.3


def rustle(sec):
    """Ein Schritt im Laub: kurzes, gedämpftes Rauschen."""
    n = int(sec * SR)
    t = np.arange(n) / n
    return band(rng.normal(size=n), 500, 2600)[:n] * t ** 0.5 * (1 - t) ** 2


def mix(sec, parts):
    out = np.zeros(int(sec * SR))
    for at, gain, x in parts:
        i = int(at * SR)
        x = x[:len(out) - i]
        out[i:i + len(x)] += gain * x / np.abs(x).max()
    return out


def loudness(x):
    """Lauteste 125 ms, A-bewertet (dB)."""
    X = np.fft.rfft(np.r_[x, np.zeros(SR // 4)])
    f2 = np.fft.rfftfreq(len(x) + SR // 4, 1 / SR) ** 2 + 1e-9
    a = 1.2589 * 12194 ** 2 * f2 ** 2 / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194 ** 2))
    y = np.fft.irfft(X * a)
    c = np.r_[0, np.cumsum(y * y)]
    w = SR // 8
    return 10 * np.log10((c[w:] - c[:-w]).max() / w)


def save(name, x):
    x = band(x, 60, 7000)[:len(x)]
    fade = int(0.18 * SR)
    x[-fade:] *= np.cos(np.linspace(0, np.pi / 2, fade)) ** 2
    x *= 10 ** ((TARGET_DBA - loudness(x)) / 20)
    x *= min(1.0, 10 ** (PEAK_DB / 20) / np.abs(x).max())
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis",
                    "-q:a", "5", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                    os.path.join(SFX, name + ".ogg")], input=x.astype(np.float32).tobytes(), check=True)
    print("%s: %.2f s, %.1f dBA, Spitze %.1f dBFS" % (name, len(x) / SR, loudness(x), 20 * np.log10(np.abs(x).max())))


D3, FIS3, A3, D4, FIS4, A4, D5, A5 = 146.83, 185.0, 220.0, 293.66, 369.99, 440.0, 587.33, 880.0

# Markttag: kleine Marktglocke, dann zwei Münzen, die auf den Tisch gelegt werden.
coin = band(load("trade_ok"), 300, 5000)
save("ability_market_day", mix(0.95, [(0, 1.0, bell(D5)), (0.14, 0.55, bell(A5)), (0.30, 0.6, coin), (0.46, 0.45, pitch(coin, 1.12))]))

# Tiefer Stollen: zwei dumpfe Hackenschläge im Fels mit Nachhall aus der Tiefe, darunter ein tiefer Holzton.
pick = band(load("res_ore")[:int(0.22 * SR)] * np.exp(-np.arange(int(0.22 * SR)) / (0.05 * SR)), 180, 1700)
stone = band(load("build_city"), 80, 900)
save("ability_deep_shaft", mix(1.1, [(0, 0.8, stone), (0, 0.55, pick), (0.32, 1.0, stone), (0.32, 0.7, pick), (0.50, 0.28, band(pick, 180, 800)),
                                     (0.68, 0.14, band(pick, 180, 600)), (0.32, 0.5, marimba(D3, 0.75)), (0.32, 0.25, marimba(A3, 0.7))]))

# Pfadfinder: drei leichte Schritte im Laub, dazu drei aufsteigende Holztöne – der Weg geht auf.
save("ability_pathfinder", mix(1.0, [(0, 0.35, rustle(0.16)), (0.19, 0.35, rustle(0.16)), (0.38, 0.4, rustle(0.2)),
                                     (0.03, 0.7, marimba(D4)), (0.22, 0.75, marimba(FIS4)), (0.41, 0.85, marimba(A4, 0.55))]))

# Kaperfahrt: eine Welle rollt an, fernes Horn, am Ende der Griff in den Beutel (ersetzt hier den Diebstahl-Ton).
t = np.linspace(0, 1, int(1.0 * SR))
wave = band(load("ambient_sea_wind")[10 * SR:11 * SR], 150, 1800)[:SR] * np.sin(np.pi * t ** 0.6) ** 2
save("ability_privateer", mix(1.15, [(0, 0.7, wave), (0, 0.6, horn(D3, 0.85)), (0.03, 0.4, horn(A3, 0.8)), (0.62, 0.4, band(load("steal"), 150, 3000))]))
