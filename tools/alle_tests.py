"""Startet alle Testreihen von Inselvölker, parallel, mit Zeitlimit je Reihe, und gibt eine Tabelle aus.

Aufruf (aus dem Projektordner; die Hüllen tools/alle_tests.sh und tools/alle_tests.ps1 rufen genau das auf):
    python tools/alle_tests.py                 alle Reihen, 3 zugleich
    python tools/alle_tests.py --schnell       nur die raschen Reihen (für jeden PR, unter 3 Minuten)
    python tools/alle_tests.py -j 6            Grenze der gleichzeitigen Godot-Prozesse
    python tools/alle_tests.py --nur=logik,save
    python tools/alle_tests.py --wiederholen=10 --nur=sofa   Wackler suchen: jede Reihe N-mal
    python tools/alle_tests.py --liste         Reihen mit Zweck und Zeitlimit zeigen

Godot: Umgebungsvariable GODOT, sonst der Pfad unten, sonst "godot" im PATH. Alles läuft --headless mit
--audio-driver Dummy. Exitcode 0 nur, wenn jede Reihe sauber endet (Exit 0), ihre Ergebniszeile ausgibt und
0 Fehler meldet. Absturz nach erfolgreichen Prüfungen (z. B. Exit 139), Zeitüberschreitung oder fehlende
Ergebniszeile zählen als Fehler. Die Ausgabe jeder Reihe liegt im Log-Ordner (am Ende genannt).
Welche Reihe was prüft: docs/tests.md.
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time

GODOT_WIN = r"C:\Users\Mattis\Godot\Godot_v4.8-stable_win64_console.exe"

# Szenen, die run_tests.gd sonst selbst als Unterprozess startet. Der Läufer startet sie als eigene Reihen
# (gleichzeitig statt nacheinander) und lässt sie in run_tests.gd aus: gleiche Abdeckung, kürzere Runde.
SZENEN_IN_LOGIK = {
    "test_mouse_scene": "maus",
    "test_archipel_input_scene": "archipel_eingabe",
    "test_sofa_scene": "sofa",
    "test_controller_scene": "controller",
    "test_layout_scene": "layout",
}

# name, Godot-Argumente, Zeitlimit s, schnell (für jeden PR), Prozesse (Godot-Prozesse, die die Reihe selbst startet:
# Host und Gäste), streng (wie run_tests.gd: jede Zeile mit FEHLER oder SCRIPT ERROR ist ein Fehler), Zweck.
# Gemessen (23.12.2026, Job-Objekt je Reihe): Jede Reihe braucht höchstens einen Kern, auch die Online-Reihen mit
# drei Prozessen (die warten fast nur auf die Leitung). -j zählt darum Reihen, --prozesse zusätzlich Prozesse.
# Reihenfolge = Startreihenfolge: lange Reihen zuerst, damit die Runde nicht auf einen Nachzügler wartet.
LOGIK = ["-s", "res://tests/run_tests.gd"]
REIHEN = [
    # dauertest in zwei Hälften zugleich (je 4–5 Partien, die Speicherprüfung über die Partien bleibt).
    ("dauertest_1", ["res://tests/dauertest.tscn", "--", "--teil=0/2"], 900, False, 1, False,
     "ganze Partien je Modus und Spielerzahl mit echter Oberfläche bis zum Sieg (1. Hälfte)"),
    ("dauertest_2", ["res://tests/dauertest.tscn", "--", "--teil=1/2"], 900, False, 1, False,
     "ganze Partien je Modus und Spielerzahl mit echter Oberfläche bis zum Sieg (2. Hälfte)"),
    ("online_stress", ["res://tests/online_stress_test.tscn"], 900, False, 3, False,
     "Host und zwei Gäste unter schlechter Leitung bis zum Sieg, klassisch"),
    ("online_mehrprozess", ["-s", "res://tests/online_multi_test.gd"], 900, False, 4, False,
     "echte Online-Partien in 2–4 Prozessen, Zustandsvergleich nach jedem Schritt (alle Fälle)"),
    ("logik_1", LOGIK + ["--", "--teil=0/2"], 900, True, 1, False,
     "Spiellogik, Regeln, Bots, Speichern, Ansichten (run_tests.gd, 1. Hälfte)"),
    ("logik_2", LOGIK + ["--", "--teil=1/2"], 900, True, 1, False,
     "Spiellogik, Regeln, Bots, Speichern, Ansichten (run_tests.gd, 2. Hälfte)"),
    ("online_stress_archipel", ["res://tests/online_stress_test.tscn", "--", "--archipel"], 900, False, 3, False,
     "Host und zwei Gäste unter schlechter Leitung bis zum Sieg, Archipel"),
    # Wie der Nachtlauf (200 Partien), klassisch und Archipel zugleich.
    ("invarianten_klassisch", ["-s", "res://tests/invarianten.gd", "--", "--partien=200", "--nur=klassisch"], 900, False, 1,
     False, "Regel-Invarianten über Zufallspartien, klassisch (Rohstoffe, Karten, Speichern/Fortsetzen)"),
    ("invarianten_archipel", ["-s", "res://tests/invarianten.gd", "--", "--partien=200", "--nur=archipel"], 900, False, 1,
     False, "Regel-Invarianten über Zufallspartien, Archipel"),
    ("netz_fuzz", ["-s", "res://tests/net_fuzz_test.gd"], 600, False, 1, False,
     "kaputte, zu große, fremde Nachrichten an den Host"),
    ("netz_browserweg", ["-s", "res://tests/web_weg_test.gd"], 300, False, 1, False,
     "Spielprotokoll über einen Relay-Dienst wie web/dienst: Mitschnitt, falscher Code, Wiederholung, Müll, Flut"),
    ("save", ["res://tests/save_test.tscn"], 900, False, 1, False,
     "Spielstände mit echter Hauptszene: Speichern, Fortsetzen, Überschreiben, beschädigte Datei"),
    ("testpartie", ["res://tests/testpartie_test.tscn"], 900, False, 1, False,
     "Testpartie mit Bots, Testhilfen, Lobby-Bots, ein Controller für alle"),
    ("archipel_regeln_1", ["-s", "res://tests/archipel_tests.gd", "--", "--teil=0/2"], 600, True, 1, False,
     "Regeln des Archipels (1. Hälfte)"),
    ("archipel_regeln_2", ["-s", "res://tests/archipel_tests.gd", "--", "--teil=1/2"], 600, True, 1, False,
     "Regeln des Archipels (2. Hälfte)"),
    ("netz_lag", ["-s", "res://tests/net_lag_test.gd"], 600, False, 8, False,
     "online unter Verzögerung, Verlust, Ausfall (sieben Fälle in eigenen Prozessen)"),
    ("online_partie", ["res://tests/online_game_test.tscn"], 900, False, 2, False,
     "zwei echte Instanzen spielen online eine ganze Partie, klassisch"),
    ("archipel_online", ["res://tests/archipel_online_test.tscn"], 900, False, 2, False,
     "zwei echte Instanzen spielen online eine ganze Partie, Archipel"),
    ("netz", ["-s", "res://tests/net_test.gd"], 600, True, 1, False,
     "Netzwerkschicht, Protokoll, Regelprüfung am Host"),
    ("controller", ["res://tests/controller_test.tscn"], 900, True, 1, True,
     "Controller getrennt/verbunden, Fokusverlust, mitten in Handel und Angebot"),
    ("treffen", ["-s", "res://tests/meet_test.gd"], 600, False, 1, False,
     "kurzer Code: Vermittlung, STUN, Rundruf im eigenen Netz (nachgebaut)"),
    ("sofa", ["res://tests/sofa_test.tscn"], 900, True, 1, True,
     "vier Menschen an einem Rechner, fremde Geräte bewirken nichts"),
    ("ui_fuzz", ["res://tests/ui_fuzz.tscn"], 900, False, 1, False,
     "zufällige Tasten durch Menü, Tutorial, Lobby, Partie, Speichern/Fortsetzen"),
    # Dieselben Varianten wie der Nachtlauf (.github/workflows/nacht.yml).
    ("ui_fuzz_seed2", ["res://tests/ui_fuzz.tscn", "--", "--steps=3000", "--seed=2", "--players=3"], 900, False, 1, False,
     "ui_fuzz zu dritt"),
    ("ui_fuzz_seed3", ["res://tests/ui_fuzz.tscn", "--", "--steps=3000", "--seed=3", "--players=2"], 900, False, 1, False,
     "ui_fuzz zu zweit"),
    ("ui_fuzz_gross", ["res://tests/ui_fuzz.tscn", "--", "--steps=3000", "--seed=4", "--board-size=1"], 900, False, 1, False,
     "ui_fuzz auf dem großen Brett"),
    ("ui_fuzz_sehr_gross", ["res://tests/ui_fuzz.tscn", "--", "--steps=3000", "--seed=5", "--board-size=2"], 900, False, 1,
     False, "ui_fuzz auf dem sehr großen Brett"),
    ("ui_fuzz_pad", ["res://tests/ui_fuzz.tscn", "--", "--steps=3000", "--seed=6", "--pad=xbox"], 900, False, 1, False,
     "ui_fuzz nur mit Controller"),
    ("ui_fuzz_maus", ["res://tests/ui_fuzz.tscn", "--", "--steps=3000", "--seed=7", "--mouse=0.25"], 900, False, 1, False,
     "ui_fuzz mit Maus"),
    ("ui_fuzz_verlust", ["res://tests/ui_fuzz.tscn", "--", "--steps=3000", "--seed=8", "--lose-at=800"], 900, False, 1, False,
     "ui_fuzz mit Controller-Verlust mitten in der Partie"),
    ("layout", ["res://tests/layout_test.tscn"], 600, True, 1, True,
     "Knöpfe bewegen sich nie: 0 px bei Hover, Fokus, Textänderung"),
    ("archipel_eingabe", ["res://tests/archipel_input_test.tscn"], 600, True, 1, True,
     "Archipel ganz ohne Maus: nur Controller, nur Tastatur, Menü bis Siegtafel"),
    ("online_lobby", ["res://tests/online_test.tscn"], 600, True, 1, False,
     "Menü, Code-Eingabe, Lobby von Host und Gast"),
    ("online_beitritt", ["res://tests/online_join_test.tscn"], 600, False, 2, False,
     "Gast tippt den Code wie ein Mensch, klassisch"),
    ("online_beitritt_archipel", ["res://tests/online_join_test.tscn", "--", "--archipel"], 600, False, 2, False,
     "Gast tippt den Code wie ein Mensch, Archipel"),
    ("archipel_bildschirm", ["res://tests/archipel_screen_test.tscn"], 900, True, 1, False,
     "Archipel-Bildschirm: Partie nur Computer, dann Mensch an der Tastatur"),
    ("maus", ["res://tests/mouse_test.tscn"], 600, True, 1, True,
     "Mausbedienung: Lobby-Beitritt, Menüklick, Bauplatzwahl"),
    ("archipel_netz", ["-s", "res://tests/archipel_net_test.gd"], 600, True, 1, False,
     "Archipel-Regelkern über die Leitung"),
    ("dorf_regeln", ["-s", "res://tests/dorf_tests.gd"], 600, True, 1, False,
     "Aufbau NEU (Dorf): Regelkern – Sammeln, Bauen, Wachsen, Schmiede, Wächter, Speichern"),
    ("dorf_bildschirm", ["res://tests/dorf_screen_test.tscn"], 600, True, 1, False,
     "Aufbau NEU (Dorf): Bildschirm, Bedienung, Menü, Fortsetzen"),
    ("dorf_text", ["res://tests/dorf_text_test.tscn"], 600, True, 1, False,
     "Aufbau NEU (Dorf): Text bleibt in seinem Rahmen (Leiste, Tafeln, alle Karten, Chat; drei Bildgrößen, de/en)"),
    ("aufbau_gebaeude", ["res://tests/aufbau_gebaeude_test.tscn"], 600, True, 1, False,
     "Aufbau-Inhalt: Gebäude-Bibliothek"),
    ("aufbau_biome", ["res://tests/aufbau_biome_inhalt_test.tscn"], 600, True, 1, False,
     "Aufbau-Inhalt: Biom-Bibliothek"),
    ("aufbau_figuren", ["-s", "res://scripts/aufbau/inhalt/figuren/figuren_test.gd"], 600, True, 1, False,
     "Aufbau-Inhalt: Figuren-Bibliothek"),
    ("aufbau_helden", ["-s", "res://scripts/aufbau/inhalt/helden/helden_test.gd"], 600, True, 1, False,
     "Aufbau-Inhalt: Helden-Bibliothek (Anführer je Volk)"),
    ("aufbau_dekor", ["res://tests/aufbau_dekor_test.tscn"], 600, True, 1, False,
     "Aufbau-Inhalt: Dekor-Bibliothek"),
    ("aufbau_wetter", ["res://tests/aufbau_wetter_test.tscn"], 600, True, 1, False,
     "Aufbau-Inhalt: Wetter-Bibliothek"),
    ("aufbau_tiere", ["-s", "res://scripts/aufbau/inhalt/tiere/tiere_test.gd"], 600, True, 1, False,
     "Aufbau-Inhalt: Tier-Bibliothek"),
    ("aufbau_regeln", ["-s", "res://tests/aufbau_tests.gd"], 600, True, 1, False,
     "Aufbau (dritter Modus): Regelkern und Computergegner"),
    ("aufbau_bildschirm", ["res://tests/aufbau_screen_test.tscn"], 600, True, 1, False,
     "Aufbau: Bildschirm und Bedienung"),
    ("aufbau_netz", ["-s", "res://tests/aufbau_net_test.gd"], 600, True, 1, False,
     "Aufbau-Regelkern über die Leitung: Mitschrift, Abbild, Abbruch, Neuabgleich"),
    ("aufbau_stufen", ["-s", "res://tests/aufbau_stufen_test.gd"], 900, True, 1, False,
     "Aufbau: drei Stufen des Computers, nachweislich verschieden stark (je Paarung 48 Partien)"),
    ("aufbau_speichern", ["-s", "res://tests/aufbau_save_test.gd"], 600, True, 1, False,
     "Aufbau: Spielstand – derselbe Stand, spielt gleich weiter, atomar, verformte Dateien"),
    ("aufbau_online", ["res://tests/aufbau_online_test.tscn"], 900, False, 2, False,
     "Aufbau online in zwei Prozessen: Lobby, ganze Partie, Abbruch, zurück in die Lobby"),
    ("beitritt", ["res://tests/join_test.tscn"], 600, True, 1, False,
     "Beitrittsablauf der Lobby"),
    ("lobby_einfach", ["res://tests/lobby_einfach_test.tscn"], 600, True, 1, False,
     "Lobby: Spieler und Computer hinzufügen/entfernen, mehrere an einem Gerät, Stufe, Start erst bereit"),
    ("lochstanzen", ["-s", "res://tests/punch_test.gd"], 600, True, 1, False,
     "Lochstanzen durch nachgebaute Heimrouter"),
]

# Ausnahmen von „eine Reihe, ein Kern“ (gemessen 24.12.2026): invarianten.gd rechnet mit Fäden, ~6 Kerne.
KERNE = {"invarianten_klassisch": 6, "invarianten_archipel": 6}

ERGEBNIS = re.compile(r"(\d+) Prüfungen(?: bestanden)?, (\d+) (?:fehlgeschlagen|Fehler)")


# Inhalts-Bibliotheken (figuren, helden, tiere) melden anders: „HELDEN-TEST OK (138 Prüfungen)“ bzw.
# „HELDEN-TEST: 2 von 138 Prüfungen fehlgeschlagen“.
INHALT_OK = re.compile(r"^[A-ZÄÖÜ]+-TEST OK \((\d+) Prüfungen")
INHALT_FEHLER = re.compile(r"^[A-ZÄÖÜ]+-TEST: (\d+) von (\d+) Prüfungen fehlgeschlagen")


def godot_pfad():
    if os.environ.get("GODOT"):
        return os.environ["GODOT"]
    if os.name == "nt" and os.path.exists(GODOT_WIN):
        return GODOT_WIN
    return shutil.which("godot") or shutil.which("godot4") or "godot"


def auswerten(name, text, streng):
    """Prüfungen und Fehler aus der Ausgabe; None, wenn die Ergebniszeile fehlt."""
    if name.startswith("ui_fuzz"):
        schluss = [z for z in text.splitlines() if z.startswith("UI_FUZZ OK") or z.startswith("UI_FUZZ FEHLER")]
        if not schluss:
            return None
        bestanden = sum(1 for z in text.splitlines() if z.startswith("UI_FUZZ") and "bestanden" in z)
        ok = schluss[-1].startswith("UI_FUZZ OK")
        return bestanden + (1 if ok else 0), 0 if ok else 1
    if name.startswith("invarianten"):
        m = re.findall(r"Invarianten: (\d+) Fehler", text)
        if not m:
            return None
        schritte = sum(int(x) for x in re.findall(r"Partien, (\d+) Schritte", text))
        return schritte, int(m[-1])
    if name.startswith("aufbau_"):
        for zeile in text.splitlines():
            m = INHALT_FEHLER.match(zeile)
            if m:
                return int(m[2]) - int(m[1]), int(m[1])
        for zeile in text.splitlines():
            m = INHALT_OK.match(zeile)
            if m:
                return int(m[1]), 0
    # Letzte Ergebniszeile des Hosts (die Gäste melden ihre eigene, mit „(Gast)“).
    treffer = None
    for zeile in text.splitlines():
        if "(Gast)" in zeile or zeile.startswith(" "):
            continue
        m = ERGEBNIS.search(zeile)
        if m:
            treffer = m
    if treffer is None:
        return None
    ok, fehler = int(treffer.group(1)), int(treffer.group(2))
    pruefungen = ok if "bestanden" in treffer.group(0) else ok - fehler
    if streng and fehler == 0:
        fehler = sum(1 for z in text.splitlines() if "FEHLER" in z or "SCRIPT ERROR" in z)
    return pruefungen + fehler, fehler


def beenden(proc):
    """Beendet genau diesen Prozess samt seinen Kindern (nie andere Godot-Prozesse)."""
    if proc.poll() is not None:
        return
    if os.name == "nt":
        subprocess.run(["taskkill", "/PID", str(proc.pid), "/T", "/F"], capture_output=True)
    else:
        try:
            os.killpg(proc.pid, 9)
        except OSError:
            proc.kill()


class _Job:
    """Windows-Job-Objekt um eine Reihe: CPU-Zeit und Speicherspitze aller ihrer Prozesse (auch der Gäste, die sie
    selbst startet); beim Zeitlimit endet damit der ganze Baum. Anderswo ohne Messung (None)."""

    def __init__(self, proc):
        self.h = None
        if os.name != "nt":
            return
        import ctypes
        k = ctypes.windll.kernel32
        k.CreateJobObjectW.restype = ctypes.c_void_p
        h = k.CreateJobObjectW(None, None)
        if not h:
            return
        # Endet der Läufer (auch abgebrochen), endet mit dem Job der ganze Prozessbaum der Reihe: keine Waisen.
        e = _Job._Extended()
        e.basic.flags = 0x2000  # JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
        k.SetInformationJobObject(ctypes.c_void_p(h), 9, ctypes.byref(e), ctypes.sizeof(e))
        if k.AssignProcessToJobObject(ctypes.c_void_p(h), ctypes.c_void_p(int(proc._handle))):
            self.h = h

    def werte(self):
        """(CPU-Sekunden, Spitze aller Prozesse zusammen in MB) oder (None, None)."""
        if self.h is None:
            return None, None
        import ctypes

        k = ctypes.windll.kernel32
        b, e = _Job._Basic(), _Job._Extended()
        cpu = mb = None
        if k.QueryInformationJobObject(ctypes.c_void_p(self.h), 1, ctypes.byref(b), ctypes.sizeof(b), None):
            cpu = (b.user + b.kernel) / 1e7
        if k.QueryInformationJobObject(ctypes.c_void_p(self.h), 9, ctypes.byref(e), ctypes.sizeof(e), None):
            mb = e.peak_job / 1048576.0
        return cpu, mb

    def beenden(self):
        if self.h is not None:
            import ctypes
            ctypes.windll.kernel32.TerminateJobObject(ctypes.c_void_p(self.h), 1)

    def schliessen(self):
        if self.h is not None:
            import ctypes
            ctypes.windll.kernel32.CloseHandle(ctypes.c_void_p(self.h))
            self.h = None



if os.name == "nt":
    import ctypes
    from ctypes import wintypes as _w

    class _Basic(ctypes.Structure):
        _fields_ = [("user", ctypes.c_int64), ("kernel", ctypes.c_int64), ("pu", ctypes.c_int64),
                    ("pk", ctypes.c_int64), ("faults", _w.DWORD), ("total", _w.DWORD), ("active", _w.DWORD),
                    ("ended", _w.DWORD)]

    class _Limit(ctypes.Structure):
        _fields_ = [("a", ctypes.c_int64), ("b", ctypes.c_int64), ("flags", _w.DWORD), ("wmin", ctypes.c_size_t),
                    ("wmax", ctypes.c_size_t), ("procs", _w.DWORD), ("aff", ctypes.c_size_t), ("prio", _w.DWORD),
                    ("sched", _w.DWORD)]

    class _Extended(ctypes.Structure):
        _fields_ = [("basic", _Limit), ("io", ctypes.c_uint64 * 6), ("pmem", ctypes.c_size_t), ("jmem", ctypes.c_size_t),
                    ("peak_proc", ctypes.c_size_t), ("peak_job", ctypes.c_size_t)]

    _Job._Basic = _Basic
    _Job._Extended = _Extended

class Lauf:
    def __init__(self, reihe, nummer, logdir, godot, zeitfaktor):
        self.name, self.args, self.limit, _, self.prozesse, self.streng, _ = reihe
        self.limit = int(self.limit * zeitfaktor)
        self.nummer = nummer
        self.log = os.path.join(logdir, "%s%s.log" % (self.name, "_%d" % nummer if nummer else ""))
        self.godot = godot
        self.code = None
        self.dauer = 0.0
        self.zeitueberschreitung = False
        self.ergebnis = None
        self.cpu = None
        self.mb = None

    def start(self):
        self.thread = threading.Thread(target=self._lauf, daemon=True)
        self.thread.start()

    def _lauf(self):
        cmd = [self.godot, "--headless", "--audio-driver", "Dummy", "--path", "."] + self.args
        t0 = time.monotonic()
        with open(self.log, "wb") as out:
            extra = {"start_new_session": True} if os.name != "nt" else {}
            proc = subprocess.Popen(cmd, stdout=out, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, **extra)
            job = _Job(proc)
            try:
                self.code = proc.wait(timeout=self.limit)
            except subprocess.TimeoutExpired:
                self.zeitueberschreitung = True
                beenden(proc)
                job.beenden()
                self.code = proc.wait()
            self.cpu, self.mb = job.werte()
            job.schliessen()
        self.dauer = time.monotonic() - t0
        with open(self.log, "rb") as f:
            text = f.read().decode("utf-8", errors="replace")
        self.ergebnis = auswerten(self.name, text, self.streng)

    def fertig(self):
        return self.code is not None and not self.thread.is_alive()

    def ok(self):
        return (not self.zeitueberschreitung and self.code == 0 and self.ergebnis is not None
                and self.ergebnis[1] == 0)

    def grund(self):
        if self.zeitueberschreitung:
            return "Zeitlimit %d s" % self.limit
        if self.ergebnis is None:
            return "keine Ergebniszeile, Exit %s" % self.code
        if self.ergebnis[1]:
            return "%d Fehler" % self.ergebnis[1]
        if self.code != 0:
            return "Exit %s nach bestandenen Prüfungen" % self.code
        return ""


def main():
    ap = argparse.ArgumentParser(description="Alle Testreihen von Inselvölker.")
    ap.add_argument("-j", "--parallel", type=int, default=3, help="höchstens so viele Kerne belegen, eine Reihe ≈ ein Kern (Ausnahmen: KERNE; Vorgabe 3)")
    ap.add_argument("--prozesse", type=int, default=0, help="höchstens so viele Godot-Prozesse zugleich (Vorgabe: ohne Grenze)")
    ap.add_argument("--schnell", action="store_true", help="nur die raschen Reihen (unter 3 Minuten)")
    ap.add_argument("--nur", default="", help="nur diese Reihen, mit Komma getrennt")
    ap.add_argument("--ohne", default="", help="diese Reihen auslassen, mit Komma getrennt")
    ap.add_argument("--wiederholen", type=int, default=1, help="jede Reihe N-mal (Wackler suchen)")
    ap.add_argument("--zeitfaktor", type=float, default=1.0, help="Zeitlimits mal diesen Faktor (langsamer Rechner)")
    ap.add_argument("--logs", default="", help="Ordner für die Ausgaben (Vorgabe: neuer Ordner im Temp-Verzeichnis)")
    ap.add_argument("--ohne-import", action="store_true", help="den Import vorab überspringen")
    ap.add_argument("--liste",action="store_true", help="Reihen zeigen und beenden")
    a = ap.parse_args()

    if a.liste:
        for r in REIHEN:
            print("%-26s %4d s  %s  %s" % (r[0], r[2], "schnell" if r[3] else "       ", r[6]))
        return 0

    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    os.chdir(root)
    namen = {r[0] for r in REIHEN}
    nur = [n for n in a.nur.split(",") if n]
    ohne = [n for n in a.ohne.split(",") if n]
    for n in nur + ohne:
        if n not in namen:
            print("Unbekannte Reihe: %s (siehe --liste)" % n)
            return 2
    reihen = [r for r in REIHEN if (not nur or r[0] in nur) and r[0] not in ohne and (not a.schnell or r[3] or r[0] in nur)]
    # Reihen anderer Zweige, die hier (noch) fehlen, überspringen wie die CI (.github/scripts/reihen.sh).
    for r in list(reihen):
        datei = next((x for x in r[1] if x.startswith("res://")), "")
        if datei and not os.path.exists(datei[len("res://"):]):
            print("--   %s (%s fehlt, übersprungen)" % (r[0], datei))
            reihen.remove(r)
    # Läuft nur ein Teil, prüft run_tests.gd die Szenen wieder selbst, die sonst eigene Reihen sind.
    gewaehlt = {r[0] for r in reihen}
    reihen = [_logik_passend(r, gewaehlt) for r in reihen]

    godot = godot_pfad()
    logdir = a.logs or tempfile.mkdtemp(prefix="inselvoelker_tests_%s_" % time.strftime("%Y%m%d_%H%M%S"))
    os.makedirs(logdir, exist_ok=True)
    j = max(1, a.parallel)
    warte = [Lauf(r, k + 1 if a.wiederholen > 1 else 0, logdir, godot, a.zeitfaktor)
             for k in range(a.wiederholen) for r in reihen]
    laufend, fertig = [], []
    t0 = time.monotonic()
    # Einmal vorab importieren: Ohne .godot/imported (frischer Checkout, neue Bilder oder Töne) fehlen sonst
    # Ressourcen, und viele Reihen, die zugleich importieren, stören sich gegenseitig.
    if not a.ohne_import:
        t = time.monotonic()
        with open(os.path.join(logdir, "_import.log"), "wb") as out:
            imp = subprocess.run([godot, "--headless", "--audio-driver", "Dummy", "--path", ".", "--import"],
                                 stdout=out, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, timeout=1800)
        print("Import %.0f s (Exit %d)" % (time.monotonic() - t, imp.returncode), flush=True)
        if imp.returncode != 0:
            print("Import fehlgeschlagen, siehe %s" % os.path.join(logdir, "_import.log"))
            return 1
    print("%d Läufe, höchstens %d zugleich%s, Logs: %s" % (len(warte), j, ", %d Godot-Prozesse" % a.prozesse if a.prozesse else "", logdir), flush=True)
    while warte or laufend:
        for l in list(warte):
            n = sum(x.prozesse for x in laufend)
            kerne = sum(min(KERNE.get(x.name, 1), j) for x in laufend)
            # Eine Reihe mit mehr Kernen oder Prozessen als erlaubt läuft allein.
            if not laufend or (kerne + min(KERNE.get(l.name, 1), j) <= j
                               and (not a.prozesse or n + l.prozesse <= a.prozesse)):
                warte.remove(l)
                l.start()
                laufend.append(l)
        for l in [l for l in laufend if l.fertig()]:
            laufend.remove(l)
            fertig.append(l)
            print("  %-4s %-28s %5.0f s  %s" % ("ok" if l.ok() else "FEHL", l.name + ("#%d" % l.nummer if l.nummer else ""),
                                              l.dauer, l.grund()), flush=True)
        time.sleep(0.2)
    gesamt = time.monotonic() - t0

    print()
    print("%-26s | %9s | %6s | %7s | %7s | %7s | %s" % ("Reihe", "Prüfungen", "Fehler", "Dauer", "CPU", "RAM", "Befund"))
    print("-" * 27 + "+" + "-" * 11 + "+" + "-" * 8 + ("+" + "-" * 9) * 3 + "+" + "-" * 30)
    schlecht = 0
    for r in reihen:
        laeufe = [l for l in fertig if l.name == r[0]]
        fehl = [l for l in laeufe if not l.ok()]
        schlecht += len(fehl)
        pr = max((l.ergebnis[0] for l in laeufe if l.ergebnis), default=0)
        fe = sum((l.ergebnis[1] if l.ergebnis else 1) if not l.ok() else 0 for l in laeufe)
        dauer = max(l.dauer for l in laeufe)
        befund = "ok" if not fehl else "; ".join(sorted({l.grund() for l in fehl}))
        if len(laeufe) > 1:
            befund = "%d/%d ok%s" % (len(laeufe) - len(fehl), len(laeufe), "" if not fehl else " – " + befund)
        cpus = [l.cpu for l in laeufe if l.cpu is not None]
        mbs = [l.mb for l in laeufe if l.mb is not None]
        cpu = "%6.0fs" % max(cpus) if cpus else "      -"
        mb = "%5.0fMB" % max(mbs) if mbs else "      -"
        print("%-26s | %9d | %6d | %6.0fs | %s | %s | %s" % (r[0], pr, fe, dauer, cpu, mb, befund))
    print()
    print("Gesamt %.0f s (%.1f min), %d von %d Läufen fehlgeschlagen. Logs: %s"
          % (gesamt, gesamt / 60, schlecht, len(fertig), logdir))
    return 1 if schlecht else 0


def _logik_passend(r, gewaehlt):
    if not r[0].startswith("logik"):
        return r
    fehlen = [t for t, reihe in SZENEN_IN_LOGIK.items() if reihe in gewaehlt]
    args = list(r[1]) + (["--ohne=" + ",".join(fehlen)] if fehlen else [])
    return (r[0], args) + r[2:]


if __name__ == "__main__":
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass
    sys.exit(main())
