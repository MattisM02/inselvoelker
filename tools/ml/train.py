"""Stufe 2: PPO mit Aktionsmaske per Self-Play und Liga (docs/ml_konzept.md).

  tools/ml/.venv/Scripts/python.exe tools/ml/train.py --run liga1 --steps 3000000 --hours 9

Fortsetzen: derselbe Aufruf setzt beim letzten Checkpoint in tools/ml/runs/<run>/ an.
Speicher: höchstens --envs Godot-Prozesse (Standard 1, maximal 2), kleine Netze, CPU.
"""
from __future__ import annotations

import argparse
import json
import random
import sys
import time
from collections import deque
from pathlib import Path

import numpy as np
import torch
from sb3_contrib import MaskablePPO
from stable_baselines3.common.callbacks import BaseCallback
from stable_baselines3.common.vec_env import DummyVecEnv

sys.path.insert(0, str(Path(__file__).resolve().parent))
from inselenv import HELD_OUT_SEED, InselEnv, PolicyCache  # noqa: E402

RUNS = Path(__file__).resolve().parent / "runs"
GAMMA = 0.997


def new_model(env, seed: int) -> MaskablePPO:
    """Frisches Netz mit den Einstellungen des Trainings (auch für das Vortraining, pretrain.py)."""
    return MaskablePPO(
        "MlpPolicy", env, device="cpu", seed=seed, verbose=0,
        n_steps=2048, batch_size=256, n_epochs=5, learning_rate=3e-4,
        gamma=GAMMA, gae_lambda=0.95, ent_coef=0.01, clip_range=0.2,
        policy_kwargs={"net_arch": {"pi": [256, 256], "vf": [256, 256]}},
    )


class League:
    """Gegner je Partie: Heuristik-Bot oder ein früherer Stand des Netzes."""

    def __init__(self, run_dir: Path, p_bot: float, keep: int, seed: int):
        self.dir = run_dir / "league"
        self.dir.mkdir(parents=True, exist_ok=True)
        self.p_bot = p_bot
        self.keep = keep
        self.rng = random.Random(seed)

    def snapshots(self) -> list[str]:
        return sorted(str(p) for p in self.dir.glob("step_*.zip"))

    def add(self, model, timesteps: int, in_use: set[str] = frozenset()) -> None:
        """Speichert einen Schnappschuss und entfernt die ältesten. Netze, die eine laufende Partie
        noch als Gegner braucht (in_use), bleiben bis zum nächsten Aufräumen liegen."""
        model.save(self.dir / f"step_{timesteps:09d}.zip")
        snaps = self.snapshots()
        for old in snaps[: max(0, len(snaps) - self.keep)]:
            if old not in in_use:
                Path(old).unlink(missing_ok=True)

    def sample(self) -> list[str]:
        snaps = self.snapshots()
        out = []
        for _ in range(3):
            if not snaps or self.rng.random() < self.p_bot:
                out.append("bot")
            elif self.rng.random() < 0.5:
                out.append(snaps[-1])
            else:
                out.append(self.rng.choice(snaps))
        return out


class LeagueCallback(BaseCallback):
    def __init__(self, args, run_dir: Path, league: League, start_time: float, total: int):
        super().__init__()
        self.args = args
        self.run_dir = run_dir
        self.league = league
        self.start_time = start_time
        self.total = total
        self.recent = deque(maxlen=400)
        self.recent_bots = deque(maxlen=400)
        self.lengths = deque(maxlen=400)
        self.next_snapshot = 0
        self.log = run_dir / "train.log"

    def _on_training_start(self) -> None:
        self.next_snapshot = (self.num_timesteps // self.args.snapshot_every + 1) * self.args.snapshot_every
        self._set_shaping()

    def _on_rollout_start(self) -> None:
        # Hilfsbelohnungen vor jeder Sammelrunde (2048 Schritte) nachführen, unabhängig von Schnappschüssen.
        self._set_shaping()

    def _set_shaping(self) -> None:
        horizon = max(1, int(self.total * self.args.shaping_fraction))
        scale = max(0.0, 1.0 - self.num_timesteps / horizon)
        self.training_env.env_method("set_shaping", scale)
        return scale

    def _on_step(self) -> bool:
        for info, done in zip(self.locals["infos"], self.locals["dones"]):
            if done and "won" in info:
                self.recent.append(1.0 if info["won"] else 0.0)
                self.lengths.append(info["turn"])
                if info.get("all_bots"):
                    self.recent_bots.append(1.0 if info["won"] else 0.0)
        if self.num_timesteps >= self.next_snapshot:
            self.next_snapshot += self.args.snapshot_every
            scale = self._set_shaping()
            self.model.save(self.run_dir / "model.zip")
            in_use = {path for opp in self.training_env.get_attr("opponents") for path in opp.values()}
            self.league.add(self.model, self.num_timesteps, in_use)
            (self.run_dir / "state.json").write_text(json.dumps({"timesteps": self.num_timesteps}))
            elapsed = (time.time() - self.start_time) / 3600
            wr = np.mean(self.recent) if self.recent else float("nan")
            wb = np.mean(self.recent_bots) if self.recent_bots else float("nan")
            line = (f"{time.strftime('%Y-%m-%d %H:%M:%S')}  Schritte {self.num_timesteps:>9}  "
                    f"Siegquote Liga {100 * wr:5.1f} %  gegen 3 Bots {100 * wb:5.1f} % (n={len(self.recent_bots)})  "
                    f"Ø Züge {np.mean(self.lengths) if self.lengths else 0:5.1f}  Hilfsbelohnung ×{scale:.2f}  ({elapsed:.2f} h)")
            print(line, flush=True)
            with self.log.open("a", encoding="utf-8") as f:
                f.write(line + "\n")
        if (time.time() - self.start_time) / 3600 >= self.args.hours:
            print("Zeitlimit erreicht", flush=True)
            return False
        return True


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser()
    ap.add_argument("--run", default="liga1")
    ap.add_argument("--steps", type=int, default=3_000_000, help="Gesamtschritte des lernenden Sitzes")
    ap.add_argument("--hours", type=float, default=9.0)
    ap.add_argument("--envs", type=int, default=1, choices=[1, 2])
    ap.add_argument("--snapshot-every", type=int, default=50_000)
    ap.add_argument("--shaping-fraction", type=float, default=0.7,
                    help="Anteil des Trainings, nach dem die Hilfsbelohnungen bei 0 sind")
    ap.add_argument("--p-bot", type=float, default=0.3, help="Anteil Heuristik-Bots unter den Gegnern")
    ap.add_argument("--keep", type=int, default=12, help="So viele ältere Netze bleiben in der Liga")
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--threads", type=int, default=1)
    ap.add_argument("--lr", type=float, default=None,
                    help="Lernrate setzen (sonst die gespeicherte); nach dem Vortraining kleiner wählen, z. B. 1e-4")
    ap.add_argument("--ent-coef", type=float, default=None,
                    help="Entropie-Gewicht setzen (sonst das gespeicherte); nach dem Vortraining z. B. 0.001")
    args = ap.parse_args()

    if args.seed * 1_000_000 + args.envs * 100_000 > HELD_OUT_SEED:
        ap.error(f"--seed zu groß: Trainings-Seeds müssen unter {HELD_OUT_SEED} (Messbereich) bleiben")
    torch.set_num_threads(args.threads)
    run_dir = RUNS / args.run
    run_dir.mkdir(parents=True, exist_ok=True)
    league = League(run_dir, args.p_bot, args.keep, args.seed)
    cache = PolicyCache(max_models=4)

    def make(i: int):
        def _f():
            start = args.seed * 1_000_000 + i * 100_000
            env = InselEnv(opponent_fn=league.sample, seed=start, cache=cache,
                           seed_limit=HELD_OUT_SEED)
            return env
        return _f

    venv = DummyVecEnv([make(i) for i in range(args.envs)])
    model_path = run_dir / "model.zip"
    if model_path.exists():
        model = MaskablePPO.load(model_path, env=venv, device="cpu")
        if args.lr is not None:
            model.learning_rate = args.lr
            model._setup_lr_schedule()
        if args.ent_coef is not None:
            model.ent_coef = args.ent_coef
        print(f"Fortgesetzt bei {model.num_timesteps} Schritten", flush=True)
    else:
        model = new_model(venv, args.seed)
    remaining = args.steps - model.num_timesteps
    if remaining <= 0:
        print("Schrittziel schon erreicht", flush=True)
        return
    cb = LeagueCallback(args, run_dir, league, time.time(), args.steps)
    try:
        model.learn(total_timesteps=remaining, callback=cb, reset_num_timesteps=False)
    finally:
        model.save(model_path)
        (run_dir / "state.json").write_text(json.dumps({"timesteps": model.num_timesteps}))
        venv.close()
    print(f"Gespeichert: {model_path} ({model.num_timesteps} Schritte)", flush=True)


if __name__ == "__main__":
    main()
