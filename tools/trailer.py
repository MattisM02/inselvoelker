"""Baut den Trailer mit einem Befehl: nimmt jede Einstellung aus tools/trailer.gd auf und schneidet sie auf den Takt.

    python tools/trailer.py --out <ordner> [--godot <exe>] [--only sturm,handel] [--cut]

--only nimmt nur diese Einstellungen neu auf, --cut schneidet nur neu. Braucht ffmpeg und einen Bildschirm (die
Aufnahme öffnet Fenster auf Bildschirm 1 und bleibt stumm). Ergebnis in <ordner>: trailer.mp4, trailer_telegram.mp4
(unter 45 MB) und kontaktbogen.png (ein Bild alle 2 Sekunden). Musik: assets/music/1_aufbruch.ogg.
"""
import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FPS = 60
BEAT = 60 / 84
# Reihenfolge und Länge in Schlägen (dieselben Längen wie SHOTS in trailer.gd).
CUT = [("meer", 8), ("wurf", 4), ("ertrag", 4), ("siedlung", 2), ("stadt", 2), ("wachsen", 4),
       ("volk0", 2), ("volk1", 2), ("volk2", 2), ("volk3", 2), ("sturm", 4), ("handel", 4),
       ("archipel", 4), ("schiffe", 4), ("bauten", 4), ("monument", 3), ("ende", 7.3)]
MUSIC = ROOT / "assets/music/1_aufbruch.ogg"
# Musikschnitt: (Takt im Stück, Anzahl Takte). Ruhiger Anfang, voller Mittelteil, Schluss mit Ausklang.
BARS = [(0, 4), (16, 4), (28, None)]
BAR0 = 0.085  # erster Schlag im Stück (Sekunden)
XF = 0.03  # Überblendung an den Musikschnitten
SFX_DB = -9


def run(*cmd, **kw):
    r = subprocess.run([str(c) for c in cmd], capture_output=True, text=True, encoding="utf8", errors="replace", **kw)
    if r.returncode:
        sys.exit("Fehler: %s\n%s" % (" ".join(map(str, cmd))[:300], r.stderr[-3000:]))
    return r


def ff(*args):
    return run("ffmpeg", "-y", "-hide_banner", "-nostats", *args)


def frames():
    """Bildzahl je Einstellung: Schnitte auf dem nächsten Bild zum Schlag, ohne dass sich Rundung aufsummiert."""
    t, out = 0.0, {}
    for name, beats in CUT:
        out[name] = round((t + beats) * BEAT * FPS) - round(t * BEAT * FPS)
        t += beats
    return out


def record(name, count, godot, work):
    """Bilder speichert die Szene selbst in 1920x1080 (Godots Film hat immer die Projektgröße 1280x720); der Film
    liefert nur den Ton."""
    tmp = work / ("roh_" + name)
    tmp.mkdir(parents=True, exist_ok=True)
    for f in tmp.iterdir():
        f.unlink()
    r = run(godot, "--path", ROOT, "--resolution", "1920x1080", "--screen", "1", "--audio-driver", "Dummy",
            "--fixed-fps", FPS, "--write-movie", tmp / "ton.avi", "res://tools/trailer.tscn", "--", "--shot=" + name,
            "--probe=" + tmp.as_posix(), "--every=1", timeout=900)
    start = re.search(r"TRAILER_START (\d+)", r.stdout)
    if not start or "SCRIPT ERROR" in r.stderr + r.stdout:
        sys.exit("Aufnahme %s fehlgeschlagen:\n%s" % (name, (r.stdout + r.stderr)[-3000:]))
    first = int(start.group(1)) - 1
    ff("-framerate", FPS, "-i", tmp / (name + "_%04d.png"), "-frames:v", count,
       "-c:v", "libx264", "-preset", "fast", "-crf", "6", "-pix_fmt", "yuv444p", work / (name + ".mkv"))
    ff("-ss", first / FPS, "-t", count / FPS, "-i", tmp / "ton.avi", "-vn", "-ar", "48000", "-ac", "2", work / (name + ".wav"))
    for f in tmp.iterdir():
        f.unlink()
    tmp.rmdir()
    print("aufgenommen:", name, count, "Bilder", flush=True)


def edit(out, work):
    names = [n for n, _ in CUT]
    total = sum(frames().values()) / FPS
    inputs = [a for n in names for a in ("-i", work / (n + ".mkv"))]
    inputs += [a for n in names for a in ("-i", work / (n + ".wav"))]
    inputs += ["-i", MUSIC]
    k = len(names)
    g = ["".join("[%d:v]" % i for i in range(k)) + "concat=n=%d:v=1:a=0,fade=out:st=%.3f:d=0.9:color=0x24170f,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p[v]" % (k, total - 0.95)]
    g.append("".join("[%d:a]" % (k + i) for i in range(k)) + "concat=n=%d:v=0:a=1,volume=%ddB[sfx]" % (k, SFX_DB))
    g.append("[%d:a]aresample=48000,asplit=%d" % (2 * k, len(BARS)) + "".join("[q%d]" % i for i in range(len(BARS))))
    # Jedes Musikstück beginnt XF vor seinem Schlag; die Überblendung liegt also vor dem Schlag, nicht darauf.
    for i, (bar, n) in enumerate(BARS):
        a = BAR0 + bar * 4 * BEAT - (XF if i else BAR0)
        end = "" if n is None else ":end=%.5f" % (BAR0 + (bar + n) * 4 * BEAT)
        g.append("[q%d]atrim=start=%.5f%s,asetpts=PTS-STARTPTS[m%d]" % (i, max(a, 0), end, i))
    last = "m0"
    for i in range(1, len(BARS)):
        g.append("[%s][m%d]acrossfade=d=%.3f:c1=qsin:c2=qsin[x%d]" % (last, i, XF, i))
        last = "x%d" % i
    g.append("[%s]atrim=start=%.3f:duration=%.3f,asetpts=PTS-STARTPTS[mu]" % (last, BAR0, total))
    g.append("[mu][sfx]amix=inputs=2:normalize=0:duration=first,afade=out:st=%.3f:d=1.2[a]" % (total - 1.2))
    ff(*inputs, "-filter_complex", ";".join(g), "-map", "[v]", "-map", "[a]", "-c:v", "libx264", "-preset", "slow",
       "-crf", "14", "-r", FPS, "-color_primaries", "bt709", "-color_trc", "bt709", "-colorspace", "bt709",
       "-c:a", "pcm_s24le", work / "schnitt.mkv")
    # Lautheit: messen, dann mit fester Verstärkung und Spitzenbegrenzer auf -14 LUFS.
    gain = 0.0
    for _ in range(3):
        chain = "volume=%.2fdB,aresample=192000,alimiter=limit=0.82:level=0:attack=3:release=80,aresample=48000" % gain
        r = ff("-i", work / "schnitt.mkv", "-vn", "-af", chain + ",loudnorm=print_format=json", "-f", "null", "-")
        m = json.loads(r.stderr[r.stderr.rindex("{"):r.stderr.rindex("}") + 1])
        gain += -14.0 - float(m["input_i"])
    chain = "volume=%.2fdB,aresample=192000,alimiter=limit=0.82:level=0:attack=3:release=80,aresample=48000" % gain
    ff("-i", work / "schnitt.mkv", "-c:v", "copy", "-af", chain, "-c:a", "aac", "-b:a", "320k", "-ar", "48000",
       "-movflags", "+faststart", out / "trailer.mp4")
    ff("-i", out / "trailer.mp4", "-c:v", "libx264", "-preset", "slow", "-b:v", "6500k", "-maxrate", "9000k",
       "-bufsize", "12000k", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart",
       out / "trailer_telegram.mp4")
    n = int(total // 2) + 1
    ff("-i", out / "trailer.mp4", "-vf", "fps=1/2:round=up:start_time=0,scale=640:-2,tile=4x%d" % -(-n // 4),
       "-frames:v", "1", "-update", "1", out / "kontaktbogen.png")
    r = ff("-i", out / "trailer.mp4", "-vn", "-af", "loudnorm=print_format=json", "-f", "null", "-")
    m = json.loads(r.stderr[r.stderr.rindex("{"):r.stderr.rindex("}") + 1])
    print("fertig: %.2f s, %s LUFS, Spitze %s dBTP" % (total, m["input_i"], m["input_tp"]))


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--godot", default=r"C:\Users\Mattis\Godot\Godot_v4.8-stable_win64_console.exe")
    p.add_argument("--only", default="")
    p.add_argument("--cut", action="store_true")
    a = p.parse_args()
    work = a.out / "arbeit"
    work.mkdir(parents=True, exist_ok=True)
    if not a.cut:
        want = a.only.split(",") if a.only else [n for n, _ in CUT]
        for name, count in frames().items():
            if name in want:
                record(name, count, a.godot, work)
    edit(a.out, work)


main()
