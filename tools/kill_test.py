"""Hart-Abbruch-Test fürs Speichern: startet tools/kill_test.gd N-mal, beendet den Prozess (nur diesen, per PID)
nach zufälliger Zeit mitten im Schreiben und prüft beim nächsten Start, dass jede Datei einen gültigen Stand hat,
der nicht hinter den zuletzt gelesenen zurückfällt.

python tools/kill_test.py [runs] [projektordner] [godot.exe]
"""
import os
import random
import re
import subprocess
import sys
import time

RUNS = int(sys.argv[1]) if len(sys.argv) > 1 else 200
PROJECT = sys.argv[2] if len(sys.argv) > 2 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = sys.argv[3] if len(sys.argv) > 3 else r"C:\Users\Mattis\Godot\Godot_v4.8-stable_win64_console.exe"
DIR = "user://kill_test_%d" % int(time.time())
KEYS = ["slot", "archipel", "settings", "stats", "erfolge", "namen"]


def run_once(kill: bool):
    p = subprocess.Popen([GODOT, "--headless", "--audio-driver", "Dummy", "--path", PROJECT, "-s",
                          "res://tools/kill_test.gd", "--", "--dir=" + DIR],
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace")
    check = None
    for line in p.stdout:
        m = re.match(r"CHECK (.*)", line.strip())
        if m:
            check = {k: int(v) for k, v in (kv.split("=") for kv in m.group(1).split())}
        if line.strip() == "LOOP":
            break
    if kill:
        time.sleep(random.uniform(0.02, 0.6))
    subprocess.run(["taskkill", "/PID", str(p.pid), "/T", "/F"], capture_output=True)
    p.wait()
    return check


def main():
    random.seed(1)
    last = {k: -1 for k in KEYS}
    bad = {k: 0 for k in KEYS}
    lost = {k: 0 for k in KEYS}
    for i in range(RUNS + 1):
        c = run_once(kill=i < RUNS)
        if c is None:
            print("Lauf %d: keine CHECK-Zeile" % i)
            continue
        if i > 0:
            for k in KEYS:
                if c[k] < 0:
                    bad[k] += 1
                elif c[k] < last[k]:
                    lost[k] += 1
        for k in KEYS:
            last[k] = max(last[k], c[k])
        if i % 20 == 0:
            print("Lauf %d: %s" % (i, c), flush=True)
    print("ERGEBNIS %d Abbrüche" % RUNS)
    for k in KEYS:
        print("  %-9s ungültig %3d  zurückgefallen %3d  letzter Zähler %d" % (k, bad[k], lost[k], last[k]))


main()
