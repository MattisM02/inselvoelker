"""Auswertung eines trainierten Netzes auf zurückgehaltenen Seeds (kommen im Training nie vor).

  tools/ml/.venv/Scripts/python.exe tools/ml/evaluate.py --model tools/ml/runs/liga1/model.zip --games 400

Zwei Messungen:
  1. gegen-bots:  Netz auf einem zufälligen Sitz gegen 3 Heuristik-Bots (25 % = gleich stark).
  2. selbstspiel: Netz auf allen 4 Sitzen. Siegquote je Volk = Balancing-Messung mit starken Bots.
Ergebnis als Text und JSON (neben dem Modell, evaluation.json).
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from collections import Counter
from pathlib import Path

import torch

sys.path.insert(0, str(Path(__file__).resolve().parent))
from inselenv import HELD_OUT_SEED, InselEnv, PolicyCache  # noqa: E402



def wilson(k: int, n: int, z: float = 1.96) -> tuple[float, float]:
    if n <= 0:
        return 0.0, 1.0
    p = k / n
    d = 1 + z * z / n
    c = (p + z * z / (2 * n)) / d
    h = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / d
    return max(0.0, c - h), min(1.0, c + h)


def play(env: InselEnv, cache: PolicyCache, model: str, games: int, seed0: int, opponents: list[str],
         deterministic: bool = False) -> dict:
    wins = Counter()
    seats = Counter()
    winner_people = Counter()
    turns = []
    for gi in range(games):
        obs, info = env.reset(options={"game_seed": seed0 + gi, "learner": gi % env.seats, "opponents": opponents})
        people = info["people"]
        done = False
        while not done:
            a = cache.act(model, obs, env.action_masks(), deterministic=deterministic)
            obs, _, term, trunc, info = env.step(a)
            done = term or trunc
        seats[people] += 1
        if info.get("won"):
            wins[people] += 1
        if info.get("winner_people"):
            winner_people[info["winner_people"]] += 1
        turns.append(info["turn"])
    return {"wins": wins, "seats": seats, "winner_people": winner_people,
            "avg_turns": sum(turns) / max(1, len(turns)), "games": games}


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", required=True)
    ap.add_argument("--games", type=int, default=400)
    ap.add_argument("--mode", choices=["beide", "gegen-bots", "selbstspiel"], default="beide")
    ap.add_argument("--deterministic", action="store_true", help="immer die wahrscheinlichste Aktion statt Stichprobe")
    args = ap.parse_args()
    torch.set_num_threads(2)
    cache = PolicyCache()
    env = InselEnv(cache=cache)
    out = {"model": args.model, "games": args.games}
    lines = []
    try:
        if args.mode in ("beide", "gegen-bots"):
            r = play(env, cache, args.model, args.games, HELD_OUT_SEED, ["bot", "bot", "bot"], args.deterministic)
            k = sum(r["wins"].values())
            lo, hi = wilson(k, args.games)
            lines.append(f"Gegen 3 Heuristik-Bots: {100 * k / args.games:.1f} % Siege "
                         f"(95-%-KI {100 * lo:.1f}–{100 * hi:.1f} %, {args.games} Partien, Ø {r['avg_turns']:.1f} Züge)")
            for p in env.peoples:
                n = r["seats"][p]
                lines.append(f"  als {p:<14} {r['wins'][p]:>4}/{n:<4} {100 * r['wins'][p] / max(1, n):5.1f} %")
            out["gegen_bots"] = {"winrate": k / args.games, "ci": [lo, hi], "per_people":
                                 {p: [r["wins"][p], r["seats"][p]] for p in env.peoples}, "avg_turns": r["avg_turns"]}
        if args.mode in ("beide", "selbstspiel"):
            m = args.model
            r = play(env, cache, m, args.games, HELD_OUT_SEED + 500_000, [m, m, m], args.deterministic)
            finished = sum(r["winner_people"].values())
            lines.append(f"Selbstspiel (Netz auf allen Sitzen), {args.games} Partien, beendet {finished}, "
                         f"Ø {r['avg_turns']:.1f} Züge:")
            per = {}
            for p in env.peoples:
                k = r["winner_people"][p]
                lo, hi = wilson(k, finished)
                lines.append(f"  {p:<14} {k:>4} Siege {100 * k / max(1, finished):5.1f} %   {100 * lo:4.1f}–{100 * hi:4.1f} %")
                per[p] = {"wins": k, "rate": k / max(1, finished), "ci": [lo, hi]}
            out["selbstspiel"] = {"finished": finished, "per_people": per, "avg_turns": r["avg_turns"]}
    finally:
        env.close()
    print("\n".join(lines))
    Path(args.model).with_name("evaluation.json").write_text(json.dumps(out, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
