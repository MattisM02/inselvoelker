"""Mutationstests für die Regel-Engine: baut automatisch kleine Fehler in die Spiellogik ein und prüft,
ob die schnellen Regeltests sie bemerken ("getötet") oder nicht ("überlebt").

Aufruf (aus dem Projektordner):
    python tools/mutation.py [--n=160] [--seed=1] [--jobs=2] [--only=game,a_game] [--ids=game:12,res:3]
        [--list] [--vorher] [--wieder=tests/mutation_vorher.json] [--out=tests/mutation_ergebnis.json]

Ablauf: Je Zieldatei werden alle Stellen gesammelt, an denen ein Mutations-Operator greift (Vergleich umdrehen,
+1/-1, Bedingung negieren, Zeile streichen, Konstante tauschen, and/or tauschen …). Daraus wählt ein fester
Zufall (--seed) eine über Dateien und Operatoren gestreute Stichprobe. Jede Mutation läuft in einer eigenen
Projektkopie (je Job eine, im Temp-Ordner; nie mehr als --jobs Godot-Prozesse), mit den Tests der Zieldatei
(--failfast, damit getötete Mutationen schnell enden). Exit-Code ≠ 0 oder Zeitüberschreitung = getötet. Eine
Mutation, die nicht kompiliert, zählt nicht mit ("ungültig").

Die Mutationsnummern sind stabil, solange die Zieldatei sich nicht ändert: --ids=game:12 wiederholt genau eine.
"""

import json
import os
import random
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.environ.get("GODOT", r"C:\Users\Mattis\Godot\Godot_v4.8-stable_win64_console.exe")

# Schnelle Regeltests (run_tests.gd), schnellste zuerst: --failfast bricht beim ersten Fehler ab.
CLASSIC_FAST = [
	"test_setup_snake_order", "test_start_roll", "test_setup_rules", "test_production", "test_storm_blocks_and_waldlaeufer",
	"test_production_shortage", "test_seven_discard_storm_steal", "test_storm_must_move", "test_steal_pick", "test_steal_random",
	"test_steal_fan", "test_seven_single_victim_and_no_cards", "test_distance_rule_and_road_connectivity",
	"test_road_blocked_by_opponent", "test_building_costs", "test_piece_limits", "test_trade_rates", "test_bank_trade",
	"test_debug_helpers", "test_player_trade", "test_trade_edge_cases", "test_dev_buy_and_timing", "test_dev_guard",
	"test_dev_road_building", "test_dev_discovery", "test_dev_monopoly", "test_dev_victory_point", "test_longest_road",
	"test_undo", "test_undo_blocked", "test_largest_army", "test_win_only_in_own_turn", "test_no_points_left",
	"test_bank_per_board", "test_win_waiting_out_of_turn", "test_simultaneous_order", "test_win_points_by_board",
	"test_ability_cooldown", "test_ability_market_day", "test_ability_deep_shaft", "test_ability_pathfinder",
	"test_ability_privateer", "test_ability_levels", "test_people_tuning", "test_actions_need_main_phase",
	"test_rand_shortage", "test_rand_pieces_out", "test_rand_boxed_in", "test_rand_longest_road", "test_regel_grenzen",
	"test_regel_luecken", "test_settlement_start_spot",
	"test_save_versions", "test_save_roundtrip", "test_seven_log_lines", "test_seven_discard_long_sim", "test_recap_sums",
	"test_gains_classic", "test_smoke_sim",
]
CLASSIC_BOARD = ["test_board_topology", "test_board_numbers_and_config_errors", "test_board_resource_fairness",
	"test_board_fair_many_seeds"]
ARCHIPEL_FAST = ["_test_map", "_test_start", "_test_yield_and_fleiss", "_test_build_rules", "_test_workshops", "_test_sea",
	"_test_provision", "_test_purpose", "_test_monument", "_test_tuning", "_test_player_trade", "_test_trade_answers",
	"_test_rand_boxed_in", "_test_monument_site", "_test_save", "_test_save_edges", "_test_storm", "_test_trade",
	"_test_bot_thinker", "_test_bots"]
ARCHIPEL_RUN = ["test_regel_luecken", "test_gains_archipel", "test_archipel_win_only_own_turn", "test_archipel_board_fair_many_seeds"]


# Gleichwertige Mutationen: ändern das Verhalten nicht (von Hand geprüft), zählen nicht in die Quote "ohne
# gleichwertige". Schlüssel: (Datei, Zeile vorher, Zeile nachher), jeweils ohne Einrückung.
EQUIVALENT = {
	("scripts/core/game.gd", "starts[board.edges[ei].a] = true", "starts[board.edges[ei].a] = false"):
		"Nur die Schlüssel von starts zählen, nicht der Wert.",
	("scripts/core/hex_board.gd", "used[edges[ei].b] = true", "used[edges[ei].b] = false"):
		"used.has() prüft nur den Schlüssel.",
	("scripts/core/hex_board.gd", "out[b] -= 1", "out[b] += 1"):
		"Sicherheitsnetz in derive_terrain greift nie: Der größere Anteil hat immer den größeren Rest.",
	("scripts/core/hex_board.gd", "changed = true", "changed = false"):
		"Dasselbe Sicherheitsnetz (nie erreicht).",
	("scripts/core/player_state.gd", "if cd > 0:", "if cd >= 0:"):
		"Bei Abklingzeit 0 ergibt die Formel wieder 0.",
	("scripts/archipel/a_game.gd", "cover[hi] = true", "cover[hi] = false"):
		"cover zählt nur Schlüssel (has, size).",
	("scripts/archipel/a_game.gd", "got[host] = true", "got[host] = false"):
		"got wird nur mit has() abgefragt.",
	("scripts/archipel/a_game.gd", "players[p].stock[good] = mini(limit, before + n) if before < limit else before",
		"players[p].stock[good] = mini(limit, before + n) if before <= limit else before"): "Bei before == limit gibt mini() ebenfalls limit.",
	("scripts/archipel/a_game.gd", 'if int(d.get("phase", 0)) < 0 or int(d.get("phase", 0)) > Phase.GAME_OVER:',
		'if int(d.get("phase", 1)) < 0 or int(d.get("phase", 0)) > Phase.GAME_OVER:'): "Ersatzwert 0 oder 1 ist beide nicht negativ.",
}


def run_tests(names):
	return ["-s", "res://tests/run_tests.gd", "--", "--failfast", "--only=" + ",".join(names)]


ARCH_INV = ["-s", "res://tests/invarianten.gd", "--", "--kurz", "--nur=archipel"]
CLASSIC_INV = ["-s", "res://tests/invarianten.gd", "--", "--kurz", "--nur=klassisch"]

# Zieldatei -> (Kurzname, Anteil an der Stichprobe, Testaufrufe nacheinander)
TARGETS = {
	"scripts/core/game.gd": ("game", 0.45, [run_tests(CLASSIC_FAST), CLASSIC_INV]),
	"scripts/core/hex_board.gd": ("hex_board", 0.12, [run_tests(CLASSIC_BOARD + CLASSIC_FAST), CLASSIC_INV]),
	"scripts/core/player_state.gd": ("player_state", 0.06, [run_tests(CLASSIC_FAST), CLASSIC_INV]),
	"scripts/core/res.gd": ("res", 0.05, [run_tests(CLASSIC_FAST), CLASSIC_INV]),
	"scripts/archipel/a_game.gd": ("a_game", 0.32, [["-s", "res://tests/archipel_tests.gd", "--", "--failfast",
		"--only=" + ",".join(ARCHIPEL_FAST)], run_tests(ARCHIPEL_RUN), ARCH_INV]),
}

SWAPS = [
	("cmp", r"<=", "<"), ("cmp", r">=", ">"), ("cmp", r"(?<![<>=!])<(?![<=])", "<="), ("cmp", r"(?<![<>=!-])>(?![>=])", ">="),
	("cmp", r"==", "!="), ("cmp", r"!=", "=="),
	("arith", r"\+=", "-="), ("arith", r"-=", "+="), ("arith", r"(?<=\w|\)|\]) \+ (?=[\w(\[])", " - "),
	("arith", r"(?<=\w|\)|\]) - (?=[\w(\[])", " + "),
	("logic", r"\band\b", "or"), ("logic", r"\bor\b", "and"), ("logic", r"\bnot ", ""),
	("const", r"\btrue\b", "false"), ("const", r"\bfalse\b", "true"), ("const", r"\bmini\(", "maxi("),
	("const", r"\bmaxi\(", "mini("),
]
NUM = re.compile(r"(?<![\w.\"'])(\d+)(?![\w.\"'])")
SKIP_LINE = re.compile(r"^\s*(#|func |static func |const \w+ = preload|extends |class_name |signal |enum |@)")


def code_part(line):
	"""Code ohne Kommentar; Strings durch gleich lange Platzhalter ersetzt (damit Operatoren darin nicht zählen)."""
	out = []
	quote = None
	i = 0
	while i < len(line):
		c = line[i]
		if quote:
			out.append(" " if c != quote else c)
			if c == "\\":
				out.append(" ")
				i += 1
			elif c == quote:
				quote = None
		elif c in "\"'":
			quote = c
			out.append(c)
		elif c == "#":
			break
		else:
			out.append(c)
		i += 1
	return "".join(out)


def candidates(path):
	lines = open(os.path.join(ROOT, path), encoding="utf-8").read().split("\n")
	out = []
	in_func = False
	for n, line in enumerate(lines):
		if re.match(r"^(static )?func ", line):
			in_func = True
			continue
		if line and not line[0].isspace():
			in_func = False
		if not in_func or SKIP_LINE.match(line) or not line.strip():
			continue
		code = code_part(line)
		if not code.strip():
			continue
		for op, pat, rep in SWAPS:
			for m in re.finditer(pat, code):
				new = line[:m.start()] + rep + line[m.end():]
				out.append({"line": n, "op": op, "old": line, "new": new})
		cond = re.match(r"^(\s*)(if|elif|while) (.+):\s*$", code)
		if cond:
			ind, kw, expr = cond.groups()
			new = "%s%s not (%s):" % (ind, kw, line[len(ind) + len(kw) + 1:len(ind) + len(kw) + 1 + len(expr)])
			out.append({"line": n, "op": "negate", "old": line, "new": new})
		for m in NUM.finditer(code):
			v = int(m.group(1))
			for nv in ([v + 1, v - 1] if v > 0 else [1]):
				out.append({"line": n, "op": "num", "old": line, "new": line[:m.start()] + str(nv) + line[m.end():]})
		stripped = code.strip()
		nxt = lines[n + 1] if n + 1 < len(lines) else ""
		indent = len(line) - len(line.lstrip("\t"))
		next_indent = len(nxt) - len(nxt.lstrip("\t"))
		if (not stripped.endswith(":") and not stripped.endswith("\\") and not stripped.startswith("var ")
				and not stripped.startswith(("else", "elif", "match", "pass")) and not stripped.endswith((",", "(", "[", "{"))
				and next_indent <= indent and not lines[n - 1].rstrip().endswith(("\\", ",", "(", "[", "{"))):
			out.append({"line": n, "op": "delete", "old": line, "new": line[:indent] + "pass"})
	return out, lines


def sample(n_total, seed, only):
	rng = random.Random(seed)
	picked = []
	for path, (short, share, _cmds) in TARGETS.items():
		if only and short not in only:
			continue
		cands, _ = candidates(path)
		for i, c in enumerate(cands):
			c["id"] = "%s:%d" % (short, i)
			c["file"] = path
		k = max(1, round(n_total * share))
		# Gestreut: je Operator reihum, je Zeile höchstens eine Mutation.
		by_op = {}
		for c in cands:
			by_op.setdefault(c["op"], []).append(c)
		for lst in by_op.values():
			rng.shuffle(lst)
		used_lines = set()
		chosen = []
		ops = sorted(by_op)
		while len(chosen) < k and any(by_op.values()):
			for op in ops:
				while by_op[op]:
					c = by_op[op].pop()
					if c["line"] not in used_lines:
						used_lines.add(c["line"])
						chosen.append(c)
						break
				if len(chosen) >= k:
					break
		picked.extend(sorted(chosen, key=lambda c: int(c["id"].split(":")[1])))
	return picked


def survivors_of(path):
	"""Überlebende eines früheren Laufs (JSON) in den heutigen Dateien wiederfinden: gleiche Zeile vorher und nachher,
	bei mehreren Treffern der nächste an der alten Zeilennummer."""
	old = [r for r in json.load(open(os.path.join(ROOT, path), encoding="utf-8")) if r["status"] == "überlebt"]
	out = []
	cache = {}
	for r in old:
		if r["file"] not in cache:
			short = TARGETS[r["file"]][0]
			cands, _ = candidates(r["file"])
			for i, c in enumerate(cands):
				c["id"] = "%s:%d" % (short, i)
				c["file"] = r["file"]
			cache[r["file"]] = cands
		hits = [c for c in cache[r["file"]] if c["old"].strip() == r["old"] and c["new"].strip() == r["new"]]
		if hits:
			out.append(min(hits, key=lambda c: abs(c["line"] + 1 - r["line"])))
		else:
			print("Nicht mehr gefunden: %s %s" % (r["id"], r["old"]))
	return out


def by_ids(ids):
	out = []
	for path, (short, _share, _cmds) in TARGETS.items():
		cands, _ = candidates(path)
		for i, c in enumerate(cands):
			c["id"] = "%s:%d" % (short, i)
			c["file"] = path
			if c["id"] in ids:
				out.append(c)
	return out


IGNORE_COPY = shutil.ignore_patterns(".git", "entwuerfe", "store", "*.mp4", "*.zip", "export", "builds")


def make_copy(i):
	d = os.path.join(tempfile.gettempdir(), "inselvoelker_mut_%d_%d" % (os.getpid(), i))
	if os.path.exists(d):
		shutil.rmtree(d)
	shutil.copytree(ROOT, d, ignore=IGNORE_COPY)
	return d


# --vorher: nur die Tests, die es vor diesem Werkzeug gab (Messung "vorher"; ohne invarianten.gd).
OLD_ONLY = False
NEW_TESTS = {"test_regel_luecken", "test_settlement_start_spot"}


def run_one(m, copy_dir, timeout):
	target = os.path.join(copy_dir, m["file"])
	original = open(target, encoding="utf-8", newline="").read()
	lines = original.split("\n")
	assert lines[m["line"]] == m["old"], "Zieldatei geändert: " + m["id"]
	lines[m["line"]] = m["new"]
	open(target, "w", encoding="utf-8", newline="").write("\n".join(lines))
	t0 = time.time()
	status = "überlebt"
	detail = ""
	try:
		for cmd in TARGETS[m["file"]][2]:
			if OLD_ONLY and "res://tests/invarianten.gd" in cmd:
				continue
			if OLD_ONLY:
				cmd = [a if not a.startswith("--only=") else "--only=" + ",".join(
					x for x in a[7:].split(",") if x not in NEW_TESTS) for a in cmd]
			try:
				p = subprocess.run([GODOT, "--headless", "--audio-driver", "Dummy", "--path", copy_dir] + cmd,
					capture_output=True, timeout=timeout, encoding="utf-8", errors="replace")
			except subprocess.TimeoutExpired:
				status, detail = "getötet", "Zeitüberschreitung"
				break
			text = p.stdout + p.stderr
			if ("Parse Error" in text or "Compile Error" in text) and os.path.basename(m["file"]) in text:
				status, detail = "ungültig", "kompiliert nicht"
				break
			if p.returncode != 0:
				status = "getötet"
				fails = [l for l in text.split("\n") if l.startswith(("FAIL", "  - ", "FEHLER"))]
				detail = (fails[0] if fails else "Exit %d" % p.returncode)[:200]
				break
	finally:
		open(target, "w", encoding="utf-8", newline="").write(original)
	return {"id": m["id"], "file": m["file"], "line": m["line"] + 1, "op": m["op"], "old": m["old"].strip(),
		"new": m["new"].strip(), "status": status, "detail": detail, "sec": round(time.time() - t0, 1)}


def main():
	opt = {"n": "160", "seed": "1", "jobs": "2", "only": "", "ids": "", "out": "", "timeout": "400"}
	flags = set()
	for a in sys.argv[1:]:
		if "=" in a:
			k, v = a.lstrip("-").split("=", 1)
			opt[k] = v
		else:
			flags.add(a.lstrip("-"))
	only = set(filter(None, opt["only"].split(",")))
	global OLD_ONLY
	OLD_ONLY = "vorher" in flags
	if opt.get("wieder"):
		muts = [m for m in survivors_of(opt["wieder"]) if not only or TARGETS[m["file"]][0] in only]
	elif opt["ids"]:
		muts = by_ids(set(opt["ids"].split(",")))
	else:
		muts = sample(int(opt["n"]), int(opt["seed"]), only)
	if "list" in flags:
		for path in TARGETS:
			if not only or TARGETS[path][0] in only:
				print("%s: %d mögliche Mutationen" % (path, len(candidates(path)[0])))
		for m in muts:
			print("%-14s %-7s Z.%-5d %s  ->  %s" % (m["id"], m["op"], m["line"] + 1, m["old"].strip(), m["new"].strip()))
		print("%d ausgewählt" % len(muts))
		return
	jobs = max(1, min(2, int(opt["jobs"])))
	copies = [make_copy(i) for i in range(jobs)]
	free = list(copies)
	lock = threading.Lock()
	results = []

	def work(m):
		with lock:
			d = free.pop()
		try:
			r = run_one(m, d, int(opt["timeout"]))
		finally:
			with lock:
				free.append(d)
		with lock:
			results.append(r)
			print("[%d/%d] %-14s %-9s %5.1fs  %s -> %s  %s" % (len(results), len(muts), r["id"], r["status"], r["sec"],
				r["old"][:60], r["new"][:60], r["detail"][:80]), flush=True)
		return r

	with ThreadPoolExecutor(max_workers=jobs) as ex:
		list(ex.map(work, muts))
	for d in copies:
		shutil.rmtree(d, ignore_errors=True)
	results.sort(key=lambda r: (r["file"], int(r["id"].split(":")[1])))
	valid = [r for r in results if r["status"] != "ungültig"]
	killed = [r for r in valid if r["status"] == "getötet"]
	print("")
	for path in TARGETS:
		v = [r for r in valid if r["file"] == path]
		if v:
			k = len([r for r in v if r["status"] == "getötet"])
			print("%-30s %3d/%3d getötet (%.0f %%)" % (path, k, len(v), 100.0 * k / len(v)))
	print("Gesamt: %d von %d gültigen Mutationen getötet (%.1f %%), %d ungültig" % (len(killed), len(valid),
		100.0 * len(killed) / max(1, len(valid)), len(results) - len(valid)))
	eq = [r for r in valid if r["status"] == "überlebt" and (r["file"], r["old"], r["new"]) in EQUIVALENT]
	print("Ohne %d gleichwertige: %d von %d getötet (%.1f %%)" % (len(eq), len(killed), len(valid) - len(eq),
		100.0 * len(killed) / max(1, len(valid) - len(eq))))
	for r in valid:
		if r["status"] == "überlebt":
			why = EQUIVALENT.get((r["file"], r["old"], r["new"]))
			print("  %s %-14s %s:%d  %s  ->  %s%s" % ("GLEICHWERTIG" if why else "ÜBERLEBT", r["id"], r["file"], r["line"],
				r["old"], r["new"], "  (" + why + ")" if why else ""))
	if opt["out"]:
		with open(os.path.join(ROOT, opt["out"]), "w", encoding="utf-8") as f:
			json.dump(results, f, ensure_ascii=False, indent=1)


if __name__ == "__main__":
	main()
