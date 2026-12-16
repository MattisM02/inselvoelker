"""Vortraining durch Nachahmung (Behavior Cloning) des Heuristik-Bots.

Ein frisch angelegtes PPO-Netz lernt, die aufgezeichneten Entscheidungen des Bots zu treffen
(tests/bc_record.gd). Danach setzt train.py mit PPO und den freigegebenen Belohnungen fort. Die
Belohnungen ändern sich dadurch nicht: Das Netz startet nur nicht mehr bei null, sondern kennt
schon Bauen, Handeln und Sturmziele.

    godot --headless --path . --script res://tests/bc_record.gd -- --games=250 --out=user://bc
    python tools/ml/pretrain.py --data <Pfad zu user://bc> --run liga3
    python tools/ml/train.py --run liga3
"""
from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path

import gymnasium as gym
import numpy as np
import torch

sys.path.insert(0, str(Path(__file__).resolve().parent))
from inselenv import placement_reward  # noqa: E402
from train import GAMMA, RUNS, new_model  # noqa: E402


class SpaceOnlyEnv(gym.Env):
    """Nur die Räume, damit PPO das Netz anlegen kann; gespielt wird hier nicht."""

    def __init__(self, obs_size: int, n_actions: int):
        self.observation_space = gym.spaces.Box(-1.0, 10.0, (obs_size,), np.float32)
        self.action_space = gym.spaces.Discrete(n_actions)

    def reset(self, *, seed=None, options=None):
        return np.zeros(self.observation_space.shape, np.float32), {}

    def step(self, action):
        raise NotImplementedError

    def action_masks(self):
        return np.ones(self.action_space.n, bool)


def load(data: Path):
    meta = json.loads((data / "meta.json").read_text(encoding="utf-8"))
    n, d, k = int(meta["samples"]), int(meta["obs_size"]), int(meta["n_actions"])
    # float16 halbiert den Speicher; die Werte sind 0/1 oder kleine Brüche.
    obs = np.fromfile(data / "obs.f32", dtype=np.float32).reshape(n, d).astype(np.float16)
    mask = np.fromfile(data / "mask.u8", dtype=np.uint8).reshape(n, k).astype(bool)
    act = np.fromfile(data / "act.i32", dtype=np.int32)
    who = np.fromfile(data / "who.i32", dtype=np.int32)
    return meta, obs, mask, act, value_targets(who, meta["results"])


def value_targets(who: np.ndarray, results: list) -> np.ndarray:
    """Wert-Ziel je Entscheidung: Platzierungsbelohnung des Sitzes am Partieende, abgezinst um die
    Zahl seiner späteren Entscheidungen. So startet auch der Wert-Kopf von PPO nicht bei null."""
    out = np.zeros(len(who), np.float32)
    later: dict[int, int] = {}
    for i in range(len(who) - 1, -1, -1):
        w = int(who[i])
        game, seat = divmod(w, 4)
        winner, vp = results[game]
        k = later.get(w, 0)
        out[i] = placement_reward(vp, seat, int(winner)) * GAMMA ** k
        later[w] = k + 1
    return out


def accuracy(policy, obs, mask, act, batch: int = 2048) -> float:
    hits = 0
    with torch.no_grad():
        for i in range(0, len(act), batch):
            o = torch.as_tensor(obs[i:i + batch].astype(np.float32))
            dist = policy.get_distribution(o, action_masks=mask[i:i + batch])
            pred = dist.distribution.probs.argmax(dim=1).numpy()
            hits += int((pred == act[i:i + batch]).sum())
    return hits / max(1, len(act))


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser()
    ap.add_argument("--data", required=True, help="Ordner mit obs.f32, mask.u8, act.i32, meta.json")
    ap.add_argument("--run", default="liga3")
    ap.add_argument("--epochs", type=int, default=8)
    ap.add_argument("--batch", type=int, default=512)
    ap.add_argument("--lr", type=float, default=3e-4)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--threads", type=int, default=1)
    args = ap.parse_args()
    torch.set_num_threads(args.threads)
    torch.manual_seed(args.seed)

    meta, obs, mask, act, ret = load(Path(args.data))
    rng = np.random.default_rng(args.seed)
    order = rng.permutation(len(act))
    n_val = max(1, len(act) // 10)
    val, tr = order[:n_val], order[n_val:]
    print(f"{len(act)} Entscheidungen ({meta['games']} Partien), Training {len(tr)}, Prüfung {n_val}", flush=True)

    run_dir = RUNS / args.run
    run_dir.mkdir(parents=True, exist_ok=True)
    if (run_dir / "model.zip").exists():
        sys.exit(f"{run_dir / 'model.zip'} gibt es schon; anderen --run wählen")
    model = new_model(SpaceOnlyEnv(int(meta["obs_size"]), int(meta["n_actions"])), args.seed)
    policy = model.policy
    opt = torch.optim.Adam(policy.parameters(), lr=args.lr)
    log = run_dir / "pretrain.log"
    t0 = time.time()
    for ep in range(args.epochs):
        rng.shuffle(tr)
        total = 0.0
        total_v = 0.0
        policy.set_training_mode(True)
        for i in range(0, len(tr), args.batch):
            idx = tr[i:i + args.batch]
            o = torch.as_tensor(obs[idx].astype(np.float32))
            dist = policy.get_distribution(o, action_masks=mask[idx])
            loss_pi = -dist.log_prob(torch.as_tensor(act[idx], dtype=torch.long)).mean()
            loss_v = torch.nn.functional.mse_loss(policy.predict_values(o).flatten(), torch.as_tensor(ret[idx]))
            loss = loss_pi + 0.5 * loss_v
            opt.zero_grad()
            loss.backward()
            torch.nn.utils.clip_grad_norm_(policy.parameters(), 0.5)
            opt.step()
            total += loss_pi.item() * len(idx)
            total_v += loss_v.item() * len(idx)
        policy.set_training_mode(False)
        acc = accuracy(policy, obs[val], mask[val], act[val])
        line = (f"{time.strftime('%Y-%m-%d %H:%M:%S')}  Epoche {ep + 1}/{args.epochs}  Verlust {total / len(tr):.3f}  Wert-Fehler {total_v / len(tr):.4f}  "
                f"Treffer auf Prüfdaten {100 * acc:.1f} %  ({(time.time() - t0) / 60:.1f} min)")
        print(line, flush=True)
        with log.open("a", encoding="utf-8") as f:
            f.write(line + "\n")
    model.save(run_dir / "model.zip")
    print(f"Gespeichert: {run_dir / 'model.zip'}", flush=True)


if __name__ == "__main__":
    main()
