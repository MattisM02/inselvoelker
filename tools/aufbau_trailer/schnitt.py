"""Aufbau-Trailer: nimmt alle Einstellungen aus Godot auf, schneidet sie auf die Musik und mischt den Ton.

Aufruf (im Projektordner):  python tools/aufbau_trailer/schnitt.py [--neu=name,name] [--nur-schnitt] [--aus=<ordner>]
Braucht Godot (GODOT oder Standardpfad), ffmpeg und einen Bildschirm (Fenster auf Bildschirm 1).
Ergebnis: ../entwuerfe/aufbau_neu/trailer/trailer.mp4 (1080p, 30 Bilder/s), dazu trailer_stumm.mp4.
Keine Higgsfield-Credits: Bild nur aus der Engine, Musik aus assets/music (von Mattis freigegeben).
"""
import os
import subprocess
import sys
import tempfile

FPS = 30
PROJEKT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GODOT = os.environ.get("GODOT", "C:/Users/Mattis/Godot/Godot_v4.8-stable_win64_console.exe")
BLENDE = 0.7  # weiche Blende zwischen den drei Teilen, Sekunden

# Je Teil ein Musikstück: Datei, Tempo (Schläge je Minute), Lage des ersten Schlags, Einstieg in Takten.
# Tempo und erster Schlag sind gemessen (Einsätze im Spektrum, Autokorrelation), nicht geschätzt.
TEILE = [
    {"musik": "10_morgennebel.ogg", "bpm": 76.0, "erster": 0.163, "ab_takt": 0,
     "bilder": [("morgen", 2), ("biome_a", 2), ("biome_b", 2), ("herde", 1)]},
    {"musik": "12_markttag.ogg", "bpm": 99.375, "erster": 0.232, "ab_takt": 0,
     "bilder": [("axt", 1), ("hacke", 1), ("sichel", 1), ("spaten", 1), ("dorf_1", 1), ("dorf_2", 1), ("dorf_3", 1),
                ("bau", 2), ("abend", 3)]},
    {"musik": "14_wettstreit_der_voelker.ogg", "bpm": 95.75, "erster": 0.325, "ab_takt": 14,
     "bilder": [("wehr", 2), ("marsch", 2), ("wz_handelsliga", 1), ("wz_bergvolk", 1), ("wz_waldlaeufer", 1),
                ("wz_seefahrerbund", 1), ("finale", 4)]},
]
AUSKLANG = 2.2  # das Schlussbild steht länger, Bild und Ton blenden aus


def lauf(args, **kw):
    r = subprocess.run(args, capture_output=True, text=True, encoding="utf-8", errors="replace", **kw)
    if r.returncode != 0:
        sys.exit("Fehler bei %s\n%s" % (" ".join(args[:4]), (r.stderr or r.stdout)[-1500:]))
    return r


def plan():
    """Legt jeden Schnitt auf einen Taktanfang (auf ganze Bilder gerundet). Liefert Teile mit Bildzahlen."""
    aus = []
    beginn = 0  # in Bildern
    for nr, teil in enumerate(TEILE):
        takt = 4 * 60.0 / teil["bpm"]
        bilder = []
        t = 0.0
        for name, takte in teil["bilder"]:
            a = round(t * FPS)
            t += takte * takt
            n = round(t * FPS) - a
            vor = round(BLENDE * FPS) if nr > 0 and not bilder else 0  # Vorlauf für die weiche Blende
            if nr == len(TEILE) - 1 and name == teil["bilder"][-1][0]:
                n += round(AUSKLANG * FPS)
            bilder.append({"name": name, "n": n + vor})
        laenge = sum(b["n"] for b in bilder)
        aus.append({"teil": teil, "bilder": bilder, "beginn": beginn, "laenge": laenge, "takt": takt})
        beginn += laenge - round(BLENDE * FPS)  # der nächste Teil beginnt mit seinem Vorlauf unter der Blende
    return aus


def aufnehmen(p, arbeit, neu):
    for teil in p:
        for b in teil["bilder"]:
            ziel = os.path.join(arbeit, b["name"] + ".mp4")
            if os.path.exists(ziel) and b["name"] not in neu:
                continue
            ordner = os.path.join(arbeit, "bilder_" + b["name"])
            sek = b["n"] / FPS
            print("Aufnahme %s (%.2f s)" % (b["name"], sek), flush=True)
            lauf([GODOT, "--audio-driver", "Dummy", "--screen", "1", "--resolution", "1920x1080", "--fixed-fps", str(FPS),
                  "--disable-vsync", "--path", PROJEKT, "res://tools/aufbau_trailer/trailer.tscn", "--",
                  "--shot=" + b["name"], "--sek=%.4f" % sek, "--film=" + ordner.replace("\\", "/")])
            lauf(["ffmpeg", "-y", "-v", "error", "-framerate", str(FPS), "-i", os.path.join(ordner, "b%05d.png"),
                  "-frames:v", str(b["n"]), "-c:v", "libx264", "-preset", "medium", "-crf", "12", "-pix_fmt", "yuv420p",
                  "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", ziel])
            # Nur die eigenen Einzelbilder dieser Einstellung wieder wegräumen.
            for f in os.listdir(ordner):
                if f.startswith("b") and f.endswith(".png"):
                    os.remove(os.path.join(ordner, f))


def schneiden(p, arbeit, aus):
    # 1. Je Teil die Einstellungen hart aneinander (Schnitte auf dem Takt).
    teile = []
    for nr, teil in enumerate(p):
        liste = os.path.join(arbeit, "teil_%d.txt" % nr)
        with open(liste, "w", encoding="utf-8") as f:
            for b in teil["bilder"]:
                f.write("file '%s'\n" % os.path.join(arbeit, b["name"] + ".mp4").replace("\\", "/"))
        ziel = os.path.join(arbeit, "teil_%d.mp4" % nr)
        lauf(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", liste, "-c", "copy", ziel])
        teile.append(ziel)
    gesamt = (p[-1]["beginn"] + p[-1]["laenge"]) / FPS
    # 2. Bild: weiche Blenden zwischen den Teilen, auf und ab aus Schwarz.
    args = ["ffmpeg", "-y", "-v", "error"]
    for t in teile:
        args += ["-i", t]
    flt = []
    vor = "[0:v]"
    for nr in range(1, len(p)):
        flt.append("%s[%d:v]xfade=transition=fade:duration=%.4f:offset=%.4f[v%d]" % (vor, nr, BLENDE, p[nr]["beginn"] / FPS, nr))
        vor = "[v%d]" % nr
    flt.append("%sfade=t=in:st=0:d=1.2,fade=t=out:st=%.3f:d=1.6,format=yuv420p[bild]" % (vor, gesamt - 1.7))
    # 3. Ton: jedes Stück setzt auf dem Schnitt ein (ein Schlag liegt auf dem Schnitt), das vorige klingt darunter aus.
    spuren = []
    for nr, teil in enumerate(p):
        m = teil["teil"]
        start = (teil["beginn"] + (round(BLENDE * FPS) if nr > 0 else 0)) / FPS  # Taktanfang des Teils im Film
        quelle = m["erster"] + m["ab_takt"] * teil["takt"]
        ende = gesamt if nr == len(p) - 1 else (p[nr + 1]["beginn"] + round(BLENDE * FPS)) / FPS + 1.0
        ein = 0.35 if nr > 0 else 0.0  # kurzer Anlauf vor dem Schnitt
        ein = min(ein, quelle)
        dauer = ende - start + ein
        args += ["-ss", "%.4f" % (quelle - ein), "-t", "%.4f" % dauer, "-i", os.path.join(PROJEKT, "assets", "music", m["musik"])]
        aus_d = 2.6 if nr == len(p) - 1 else 1.4
        kette = "[%d:a]afade=t=in:st=0:d=%.2f,afade=t=out:st=%.3f:d=%.2f,adelay=%d:all=1[a%d]" % (
            len(p) + nr, 1.5 if nr == 0 else max(ein, 0.05), dauer - aus_d, aus_d, round((start - ein) * 1000), nr)
        flt.append(kette)
        spuren.append("[a%d]" % nr)
    flt.append("%samix=inputs=%d:normalize=0:duration=longest,alimiter=limit=0.89,apad[ton]" % ("".join(spuren), len(spuren)))
    ziel = os.path.join(aus, "trailer.mp4")
    args += ["-filter_complex", ";".join(flt), "-map", "[bild]", "-map", "[ton]", "-t", "%.4f" % gesamt, "-r", str(FPS),
             "-c:v", "libx264", "-preset", "slow", "-crf", "20", "-colorspace", "bt709", "-color_primaries", "bt709",
             "-color_trc", "bt709", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", ziel]
    lauf(args)
    lauf(["ffmpeg", "-y", "-v", "error", "-i", ziel, "-an", "-c:v", "copy", os.path.join(aus, "trailer_stumm.mp4")])
    print("Fertig: %s (%.1f s)" % (ziel, gesamt))
    for teil in p:
        t = teil["beginn"]
        for i, b in enumerate(teil["bilder"]):
            print("  %6.2f s  %s" % (t / FPS, b["name"]))
            t += b["n"]


def main():
    neu = []
    nur_schnitt = False
    aus = os.path.abspath(os.path.join(PROJEKT, "..", "entwuerfe", "aufbau_neu", "trailer"))
    arbeit = os.path.join(tempfile.gettempdir(), "aufbau_trailer")
    for a in sys.argv[1:]:
        if a.startswith("--neu="):
            neu = a.split("=", 1)[1].split(",")
        elif a == "--nur-schnitt":
            nur_schnitt = True
        elif a.startswith("--aus="):
            aus = os.path.abspath(a.split("=", 1)[1])
        elif a.startswith("--arbeit="):
            arbeit = os.path.abspath(a.split("=", 1)[1])
    os.makedirs(aus, exist_ok=True)
    os.makedirs(arbeit, exist_ok=True)
    p = plan()
    if not nur_schnitt:
        aufnehmen(p, arbeit, neu)
    schneiden(p, arbeit, aus)


if __name__ == "__main__":
    main()
