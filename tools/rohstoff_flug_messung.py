"""Wertet die CSV von tools/rohstoff_flug_video.gd aus: Ruck, Sprünge, Überlagerung und Gleichlauf mit der Zahl.
Aufruf: python tools/rohstoff_flug_messung.py DATEI.csv [DATEI2.csv ...]"""
import sys, collections, math

times = {}
fxt = {}

def tracks(path):
    by = collections.defaultdict(list)
    counts = {}
    times.clear()
    fxt.clear()
    for line in open(path, encoding="utf-8"):
        a = line.strip().split(";")
        if a[1] == "flug":
            by[a[2]].append((int(a[0]), float(a[3]), float(a[4]), float(a[5]), float(a[6])))
        elif a[1] == "fxzeit":
            fxt[int(a[0])] = int(a[2])
        elif a[1] == "zeit":
            times[int(a[0])] = float(a[2])
        elif a[1] == "zahl" and a[3]:
            counts.setdefault(int(a[0]), {})[int(a[2])] = [int(x) for x in a[3].split(",")]
    out = []
    for rows in by.values():
        cur = [rows[0]]
        for r in rows[1:]:
            if r[0] != cur[-1][0] + 1:
                out.append(cur); cur = []
            cur.append(r)
        out.append(cur)
    return out, counts

def report(path):
    ts, counts = tracks(path)
    start_jump = []; end_stop = []; max_acc = []; first_alpha = []; last_vis = []; kinks = 0
    ends = collections.Counter()
    for t in ts:
        if len(t) < 6: continue
        v = [math.hypot(t[i+1][1]-t[i][1], t[i+1][2]-t[i][2]) for i in range(len(t)-1)]
        acc = [abs(v[i+1]-v[i]) for i in range(len(v)-1)]
        start_jump.append(v[0]); max_acc.append(max(acc)); first_alpha.append(t[0][4])
        last_vis.append(t[-1][3] * t[-1][4])
        # Knick: Richtung dreht zwischen zwei Bildern um mehr als 35 Grad bei spürbarem Tempo
        for i in range(len(t)-2):
            ax, ay = t[i+1][1]-t[i][1], t[i+1][2]-t[i][2]; bx, by = t[i+2][1]-t[i+1][1], t[i+2][2]-t[i+1][2]
            la, lb = math.hypot(ax, ay), math.hypot(bx, by)
            if la > 2.0 and lb > 2.0 and (ax*bx+ay*by)/(la*lb) < math.cos(math.radians(35)): kinks += 1
        ends[t[-1][0]] += 1
    # Überlagerung: ruhende Münzen (Tempo < 0,5 px/Bild), die näher als 3 px beieinander liegen
    rest = collections.defaultdict(list)
    for t in ts:
        for i in range(1, len(t)):
            if math.hypot(t[i][1]-t[i-1][1], t[i][2]-t[i-1][2]) < 0.5 and t[i][4] > 0.5:
                rest[t[i][0]].append((t[i][1], t[i][2]))
    overlap = sum(1 for pts in rest.values() for i in range(len(pts)) for j in range(i) if math.hypot(pts[i][0]-pts[j][0], pts[i][1]-pts[j][1]) < 3.0)
    # Gleichlauf: Bilder zwischen dem letzten voll sichtbaren Bild einer Münze und dem Hochzählen einer Zahl
    # (Ankünfte und Zählschritte der Reihe nach gepaart).
    ups = []
    for f in sorted(counts):
        if f - 1 in counts:
            for p in counts[f]:
                for r, v in enumerate(counts[f][p]):
                    old = counts[f - 1].get(p, counts[f][p])[r]
                    ups += [f] * max(0, v - old)
    full = sorted(max((r[0] for r in t if r[4] >= 0.99), default=t[-1][0]) for t in ts if len(t) >= 6)
    lag = []
    for f in full:
        if not ups: break
        u = min(ups, key=lambda c: abs(c - f))
        if abs(u - f) <= 12:
            lag.append(abs(u - f)); ups.remove(u)
    n = len(start_jump)
    if n == 0:
        print(path, ": keine Flüge"); return
    print(path)
    print("  Flüge: %d" % n)
    print("  Tempo im ersten Bild (px/Bild): Mittel %.1f, größter %.1f" % (sum(start_jump)/n, max(start_jump)))
    print("  größte Tempoänderung von Bild zu Bild (px/Bild²): Mittel %.1f, größte %.1f" % (sum(max_acc)/n, max(max_acc)))
    print("  Knicke in der Bahn (> 35 Grad): %d" % kinks)
    print("  Sichtbarkeit im letzten Bild (Größe x Deckkraft, 0 = weich weg): Mittel %.2f" % (sum(last_vis)/n))
    print("  ruhende Münzen übereinander (Paare x Bilder, Abstand < 3 px): %d" % overlap)
    if fxt:
        v = sorted(fxt[f] for f in fxt if any(t[0][0] <= f <= t[-1][0] for t in ts))
        if v: print("  Rechenzeit des Flug-Codes je Bild (µs): Mittel %.0f, 99 %% unter %d, größte %d" % (sum(v)/len(v), v[int(len(v)*0.99)], v[-1]))
    if times:
        starts = {t[0][0] for t in ts}
        fly = [times[f] for f in times if any(t[0][0] <= f <= t[-1][0] for t in ts)]
        first = [times[f] for f in starts if f in times]
        idle = [times[f] for f in times if not any(t[0][0] <= f <= t[-1][0] for t in ts)]
        if fly and idle and first:
            print("  Rechenzeit je Bild (ms): ohne Flug Mittel %.2f, im Flug Mittel %.2f / größte %.2f, im Startbild größte %.2f" % (sum(idle)/len(idle), sum(fly)/len(fly), max(fly), max(first)))
    if lag: print("  Abstand Ankunft – Hochzählen (Bilder): Mittel %.1f, größter %d (%d von %d gepaart)" % (sum(lag)/len(lag), max(lag), len(lag), len(full)))

sys.stdout.reconfigure(encoding="utf-8")
for p in sys.argv[1:]:
    report(p)
