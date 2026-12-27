"""Layout-Prüfung über alle Bildschirme × Sprache × UI-Größe × Schriftgröße × Auflösung.

Startet tools/bilder_tour.tscn mit --audit je Kombination (höchstens --jobs Godot-Fenster gleichzeitig, auf
--screen 1) und fasst die Befunde von tools/text_fit.gd und tools/layout_audit.gd zusammen:
abgeschnittene Texte, Überdeckung von Knöpfen/Texten/Wappen/Zahlen, zu kleine Knöpfe, Fokus auf mehr als einer
Fläche.

    python tools/layout_matrix.py [--godot <exe>] [--out <ordner>] [--jobs 2] [--quick]

--combo 1280x720_de_ui125_t130 prüft nur diese Kombination(en). --quick prüft nur die Ecken der Matrix (de/100/100/720p, en/125/130 in 960×540 und 21:9). Ergebnis:
<out>/zusammenfassung.txt; Exit-Code 1, wenn es Befunde gibt.
"""

import argparse
import itertools
import os
import subprocess
import sys
import time
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = r"C:\Users\Mattis\Godot\Godot_v4.8-stable_win64_console.exe"
SIZES = ["1280x720", "1920x1080", "2560x1080", "960x540"]
LANGS = ["de", "en"]
UIS = [100, 125]
TEXTS = [100, 130]


def tag(size, lang, ui, text):
    return f"{size}_{lang}_ui{ui}_t{text}"


def run(godot, out, combo, long=False):
    size, lang, ui, text = combo
    w, h = size.split("x")
    args = [godot, "--path", ROOT, "--audio-driver", "Dummy", "--screen", "1", "--fixed-fps", "60",
            "--resolution", size, "res://tools/bilder_tour.tscn", "--", "--audit", f"--out={out}",
            f"--size={size}"]
    if lang != "de":
        args.append(f"--lang={lang}")
    if ui != 100:
        args.append(f"--ui={ui}")
    if text != 100:
        args.append(f"--text={text}")
    if long:
        args.append("--long")
    t0 = time.time()
    with open(os.path.join(out, tag(*combo) + ".log"), "w", encoding="utf-8", errors="replace") as log:
        rc = subprocess.call(args, stdout=log, stderr=subprocess.STDOUT, timeout=900)
    return combo, rc, time.time() - t0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", default=GODOT)
    ap.add_argument("--out", default=os.path.join(os.path.dirname(ROOT), "entwuerfe", "layout_matrix"))
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--quick", action="store_true")
    ap.add_argument("--combo", action="append", default=[],
                    help="nur diese Kombination, z. B. 1280x720_de_ui125_t130 (mehrfach möglich)")
    ap.add_argument("--long", action="store_true", help="längste Namen, Version und Speicherhinweis (bilder_tour --long)")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    combos = list(itertools.product(SIZES, LANGS, UIS, TEXTS))
    if a.quick:
        combos = [("1280x720", "de", 100, 100), ("960x540", "en", 125, 130), ("2560x1080", "en", 125, 130)]
    if a.combo:
        combos = [c for c in combos if tag(*c) in a.combo]
    t0 = time.time()
    with ThreadPoolExecutor(a.jobs) as ex:
        results = list(ex.map(lambda c: run(a.godot, a.out, c, a.long), combos))
    per = {}
    where = defaultdict(list)
    crashed = []
    for combo, rc, secs in results:
        t = tag(*combo)
        path = os.path.join(a.out, t + ("_lang" if a.long else "") + "_befunde.txt")
        if rc != 0 or not os.path.exists(path):
            crashed.append(f"{t}: Rundgang abgebrochen (Exit {rc}), siehe {t}.log")
            continue
        lines = [ln for ln in open(path, encoding="utf-8").read().splitlines() if ln.strip()]
        per[t] = len(lines)
        for ln in lines:
            _, screen, msg = ln.split(" | ", 2)
            where[f"{screen} | {msg}"].append(t)
    rep = [f"Layout-Matrix: {len(combos)} Kombinationen, {sum(per.values())} Befunde, "
           f"{len(where)} verschiedene, {len(crashed)} abgebrochen, {time.time() - t0:.0f} s", ""]
    rep += crashed
    rep.append("Befunde je Kombination:")
    rep += [f"  {t}: {n}" for t, n in sorted(per.items())]
    rep.append("")
    rep.append("Befunde (Bildschirm | Befund – in welchen Kombinationen):")
    for k, ts in sorted(where.items(), key=lambda kv: (-len(kv[1]), kv[0])):
        rep.append(f"  [{len(ts)}×] {k}")
        rep.append(f"      {', '.join(sorted(ts)) if len(ts) < len(combos) else 'alle'}")
    text = "\n".join(rep) + "\n"
    open(os.path.join(a.out, "zusammenfassung.txt"), "w", encoding="utf-8").write(text)
    print(text[:3000])
    print("Zusammenfassung:", os.path.join(a.out, "zusammenfassung.txt"))
    return 1 if where or crashed else 0


if __name__ == "__main__":
    sys.exit(main())
