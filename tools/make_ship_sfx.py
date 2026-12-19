"""Mischt die Schiffstöne (assets/sfx/ship_*.ogg) und die Erkennungsmelodie des Händlers (merchant.ogg).

Alles selbst berechnet (Rauschen, schwingende Holzkörper, Glocke, Zupfton), ohne Downloads und ohne Generierung.
Gleicher Startwert, also immer dasselbe Ergebnis. Aufruf im Projektordner: python tools/make_ship_sfx.py
(braucht numpy und ffmpeg). Prüft am Ende Pegel, Knackser und die Naht der Schleife an den fertigen Dateien.
"""
import os
import subprocess

import numpy as np

SR = 44100
SFX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx")
rng = np.random.default_rng(1219)


def band(x, lo, hi):
    """Weicher Bandpass, ringförmig gerechnet: Eine Schleife bleibt eine Schleife."""
    f = np.fft.rfftfreq(len(x), 1 / SR) + 1e-9
    return np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (f / hi) ** 4) / np.sqrt(1 + (lo / f) ** 4), len(x))


def noise(sec, lo, hi):
    x = band(rng.normal(size=int(sec * SR)), lo, hi)
    return x / np.abs(x).max()


def tone(freq, partials, sec, attack=0.004):
    """Angeschlagener Klangkörper: (Vielfaches, Stärke, Abklingzeit) je Teilton."""
    t = np.arange(int(sec * SR)) / SR
    x = sum(a * np.sin(2 * np.pi * freq * m * t) * np.exp(-t / d) for m, a, d in partials)
    return x * np.minimum(t / attack, 1)


def bell(f, sec=1.6):
    return tone(f, [(1, 1, 0.55), (2.0, 0.3, 0.35), (2.76, 0.14, 0.2), (5.4, 0.03, 0.06)], sec)


def pluck(f, sec=0.9):
    """Gezupfte Saite: viele Obertöne, die hohen verklingen zuerst."""
    return tone(f, [(n, 1.0 / n ** 1.5, 0.4 / n ** 0.8) for n in range(1, 8)], sec, 0.003)


def creak(sec, f0, f1):
    """Knarrendes Holz: ruckelnde Reibung (Impulse mit gleitender Rate f0 -> f1) regt die Planken an."""
    n = int(sec * SR)
    t = np.arange(n) / n
    rate = f0 + (f1 - f0) * t + 5 * np.sin(2 * np.pi * 2.3 * t + rng.uniform(0, 6))
    hits = np.diff(np.floor(np.cumsum(rate) / SR), prepend=0) > 0
    x = hits * rng.uniform(0.5, 1.0, n)
    ring = sum(a * tone(f, [(1, 1, d)], 0.12, 0.0015) for f, a, d in [(310, 1, 0.016), (560, 0.7, 0.012), (930, 0.35, 0.008), (1500, 0.12, 0.005)])
    x = np.convolve(x, ring)[:n]
    return x / np.abs(x).max() * np.sin(np.pi * t) ** 0.8


def flutter(sec):
    """Segel fängt Wind: Rauschen, das erst schnell, dann langsamer schlägt und ausklingt."""
    n = int(sec * SR)
    t = np.arange(n) / SR
    beat = 2 * np.pi * np.cumsum(11.0 - 5.0 * t / sec + rng.normal(0, 0.3)) / SR
    env = (0.5 + 0.5 * np.sin(beat)) ** 2.2 * np.minimum(t / 0.05, 1) * (1 - t / sec) ** 1.3
    return noise(sec, 180, 1500) * env


def splash(sec):
    """Sanftes Platschen: weiches Rauschen und ein paar Blasen."""
    n = int(sec * SR)
    t = np.arange(n) / SR
    x = noise(sec, 250, 1900) * np.minimum(t / 0.06, 1) * np.exp(-t / 0.22) * 0.7
    for _ in range(9):
        i = int(rng.uniform(0.04, sec * 0.6) * SR)
        b = np.arange(int(0.06 * SR)) / SR
        f = rng.uniform(380, 900)
        bub = np.sin(2 * np.pi * (f * b + f * 2.2 * b * b)) * np.sin(np.pi * b / b[-1]) ** 2
        x[i:i + len(b)] += 0.14 * rng.uniform(0.4, 1) * bub[:max(0, n - i)]
    return x


def thud(f):
    """Rumpf stupst ans Holz des Stegs."""
    x = tone(f, [(1, 1, 0.09), (2.3, 0.45, 0.045), (4.1, 0.15, 0.02)], 0.4, 0.005)
    return x + 0.1 * np.pad(noise(0.08, 200, 1200) * np.hanning(int(0.08 * SR)), (0, len(x) - int(0.08 * SR)))


def mix(sec, parts):
    out = np.zeros(int(sec * SR))
    for at, gain, x in parts:
        i = int(at * SR)
        x = x[:len(out) - i]
        out[i:i + len(x)] += gain * x / np.abs(x).max()
    return out


def weighted(x):
    f2 = np.fft.rfftfreq(len(x), 1 / SR) ** 2 + 1e-9
    a = 1.2589 * 12194 ** 2 * f2 ** 2 / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194 ** 2))
    return np.fft.irfft(np.fft.rfft(x) * a, len(x))


def loudness(x):
    """Lauteste 125 ms, A-bewertet (dB)."""
    c = np.r_[0, np.cumsum(weighted(np.r_[x, np.zeros(SR // 4)]) ** 2)]
    w = SR // 8
    return 10 * np.log10((c[w:] - c[:-w]).max() / w)


def save(name, x, dba, loop=False):
    x = band(x, 70, 5500)
    if not loop:
        x[:88] *= np.linspace(0, 1, 88)
        fade = int(0.2 * SR)
        x[-fade:] *= np.cos(np.linspace(0, np.pi / 2, fade)) ** 2
    x = x * 10 ** ((dba - loudness(x)) / 20)
    x *= min(1.0, 10 ** (-6 / 20) / np.abs(x).max())
    path = os.path.join(SFX, name + ".ogg")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis",
                    "-q:a", "5", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", path],
                   input=x.astype(np.float32).tobytes(), check=True)
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-"], capture_output=True, check=True).stdout
    y = np.frombuffer(raw, np.float32).astype(float)
    # Knackser: größter Sprung zwischen zwei Abtastwerten im Verhältnis zur Spitze; Rand bzw. Naht genauso.
    peak = np.abs(y).max()
    jump = np.abs(np.diff(y)).max() / peak
    edge = abs(y[0] - y[-1]) / peak if loop else max(abs(y[0]), abs(y[-1])) / peak
    print("%-14s %.2f s  %.1f dBA  Spitze %.1f dBFS  größter Sprung %.2f  %s %.3f" % (
        name, len(y) / SR, loudness(y), 20 * np.log10(peak), jump, "Naht" if loop else "Rand", edge))
    assert jump < 0.35 and edge < (jump * 1.2 if loop else 0.02), name


for i, (f0, f1) in enumerate([(26, 44), (40, 24), (30, 52)]):
    save("ship_off_%d" % (i + 1), mix(1.7, [(0, 1.0, flutter(1.1 + 0.15 * i)), (0.45 + 0.1 * i, 0.5, creak(0.75, f0, f1))]), -31.0)
    save("ship_land_%d" % (i + 1), mix(1.3, [(0, 0.55, splash(1.1)), (0.12 + 0.05 * i, 0.9, thud([128, 112, 143][i])),
                                             (0.36, 0.28, thud([150, 137, 120][i])), (0.45, 0.22, creak(0.5, f1, f0))]), -31.0)
save("ship_bell", mix(2.0, [(0, 1.0, bell(1174.66)), (0.42, 0.6, bell(1174.66, 1.5))]), -34.0)

# Fahrt: 8 s Bugwasser, das im Takt der Wellen an- und abschwillt, darin drei leise Knarrer. Ringförmig, also ohne Naht.
n = 8 * SR
t = np.arange(n) / n
water = noise(8, 250, 1700) * (0.6 + 0.25 * np.sin(2 * np.pi * 3 * t) + 0.15 * np.sin(2 * np.pi * 7 * t + 1.0))
water += 0.5 * noise(8, 900, 3200) * np.maximum(0, np.sin(2 * np.pi * 3 * t - 0.6)) ** 3
for at, f0, f1, g in [(1.3, 24, 38, 0.16), (4.1, 34, 22, 0.13), (6.2, 28, 40, 0.11)]:
    c = creak(0.9, f0, f1)
    water[int(at * SR):int(at * SR) + len(c)] += g * c
save("ship_sail", water, -33.0, True)

# Händler: Schiffsglocke, dann vier gezupfte Töne aufwärts (D-Dur wie die Musik).
D4, A4, D5, E5, FIS5, A5 = 293.66, 440.0, 587.33, 659.26, 739.99, 880.0
save("merchant", mix(1.95, [(0, 0.6, bell(D5, 1.9)), (0.28, 0.75, pluck(A4)), (0.46, 0.8, pluck(D5)), (0.64, 0.8, pluck(E5)),
                            (0.86, 1.0, pluck(FIS5, 1.1)), (0.86, 0.5, pluck(D4, 1.1)), (0.86, 0.22, bell(A5, 1.0))]), -26.0)
