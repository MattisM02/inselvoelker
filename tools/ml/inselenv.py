"""Gymnasium-Umgebung für Inselvölker. Die Regeln laufen in Godot (tests/rl_env_server.gd).

Ein lernender Sitz pro Partie; die drei anderen Sitze spielen Liga-Gegner:
  - "bot":  Heuristik-Bot in Godot (Gewichte aus data/bot_weights.json)
  - Pfad zu einem gespeicherten Netz (.zip): ältere Version aus der Liga
Belohnungen laut docs/ml_konzept.md. Hilfsbelohnungen werden mit shaping_scale (1 -> 0) skaliert.
"""
from __future__ import annotations

import base64
import json
import os
import random
import socket
import subprocess
import time
from pathlib import Path

import gymnasium as gym
import numpy as np

PROJECT = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT", r"C:\Users\Mattis\Godot\Godot_v4.8-stable_win64_console.exe")

# Belohnungen (docs/ml_konzept.md)
R_WIN = 1.0
R_SECOND = 0.3
R_VP_GAIN = 0.05
R_VP_LOSS = -0.05
R_INVALID = -0.01
R_DISCARD = -0.02
# Nach so vielen ungültigen Aktionen in Folge wird die Partie abgebrochen (sollte mit Maske nie passieren).
MAX_INVALID = 50
# Partien ab diesem Seed sind für die Messung reserviert (evaluate.py); das Training bleibt darunter.
HELD_OUT_SEED = 900_000_000


def _free_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


class GodotConnection:
    """Startet einen Godot-Prozess mit dem Umgebungs-Server und spricht mit ihm über TCP."""

    def __init__(self, board: str = "standard"):
        self.port = _free_port()
        self.proc = subprocess.Popen(
            [GODOT, "--headless", "--path", str(PROJECT), "--script", "res://tests/rl_env_server.gd",
             "--", f"--port={self.port}", f"--board={board}"],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )
        self.sock = None
        deadline = time.time() + 60
        while time.time() < deadline:
            try:
                self.sock = socket.create_connection(("127.0.0.1", self.port), timeout=5)
                break
            except OSError:
                if self.proc.poll() is not None:
                    raise RuntimeError("Godot-Umgebung ist beim Start beendet worden")
                time.sleep(0.2)
        if self.sock is None:
            self.proc.kill()
            raise RuntimeError("Godot-Umgebung antwortet nicht")
        self.sock.settimeout(120)
        self.sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        self.file = self.sock.makefile("rb")

    def call(self, msg: dict) -> dict:
        self.sock.sendall((json.dumps(msg) + "\n").encode())
        line = self.file.readline()
        if not line:
            raise RuntimeError("Godot-Umgebung hat die Verbindung beendet")
        data = json.loads(line)
        if "error" in data:
            raise RuntimeError("Godot: " + data["error"])
        return data

    def close(self) -> None:
        try:
            self.sock.sendall(b'{"cmd":"quit"}\n')
        except OSError:
            pass
        try:
            self.proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            self.proc.kill()


def decode(state: dict, obs_size: int, n_actions: int, seat: int | None = None):
    """Beobachtung und Maske. Nach Partieende die letzte Beobachtung aus Sicht von seat
    (wichtig bei Abbruch: PPO schätzt den Restwert aus diesem Zustand)."""
    if state.get("done"):
        mask = np.zeros(n_actions, bool)
        finals = state.get("final_obs")
        if seat is not None and finals:
            return np.frombuffer(base64.b64decode(finals[seat]), dtype=np.float32).copy(), mask
        return np.zeros(obs_size, np.float32), mask
    obs = np.frombuffer(base64.b64decode(state["obs"]), dtype=np.float32).copy()
    mask = np.frombuffer(base64.b64decode(state["mask"]), dtype=np.uint8).astype(bool)
    return obs, mask


def placement_reward(vp: list[int], seat: int, winner: int) -> float:
    if winner == seat:
        return R_WIN
    if winner < 0:
        return 0.0
    better = sum(1 for i, v in enumerate(vp) if i != seat and v > vp[seat])
    return R_SECOND if better == 1 else 0.0


class PolicyCache:
    """Lädt Liga-Netze bei Bedarf (höchstens max_models gleichzeitig im Speicher)."""

    def __init__(self, max_models: int = 4):
        self.max_models = max_models
        self.models: dict[str, object] = {}

    def get(self, path: str):
        if path not in self.models:
            from sb3_contrib import MaskablePPO
            if len(self.models) >= self.max_models:
                self.models.pop(next(iter(self.models)))
            self.models[path] = MaskablePPO.load(path, device="cpu")
        return self.models[path]

    def act(self, path: str, obs: np.ndarray, mask: np.ndarray, deterministic: bool = False) -> int:
        action, _ = self.get(path).predict(obs, action_masks=mask, deterministic=deterministic)
        return int(action)


class InselEnv(gym.Env):
    """Ein lernender Sitz gegen drei Liga-Gegner. opponent_fn() liefert je Partie 3 Gegner
    ("bot" oder Pfad zu einem Netz)."""

    metadata = {"render_modes": []}

    def __init__(self, opponent_fn=None, seed: int = 0, board: str = "standard", cache: PolicyCache | None = None,
                 seed_limit: int | None = None):
        super().__init__()
        self.seed_limit = seed_limit
        self.conn = GodotConnection(board)
        spec = self.conn.call({"cmd": "spec"})
        self.obs_size = int(spec["obs_size"])
        self.n_actions = int(spec["n_actions"])
        self.peoples = list(spec["peoples"])
        self.seats = int(spec["seats"])
        self.observation_space = gym.spaces.Box(-1.0, 10.0, (self.obs_size,), np.float32)
        self.action_space = gym.spaces.Discrete(self.n_actions)
        self.opponent_fn = opponent_fn or (lambda: ["bot", "bot", "bot"])
        self.cache = cache or PolicyCache()
        self.rng = random.Random(seed)
        self.next_seed = seed
        self.shaping_scale = 1.0
        self.learner = 0
        self.opponents: dict[int, str] = {}
        self.state: dict = {}
        self.mask = np.zeros(self.n_actions, bool)
        self.last_vp = 0
        self.last_discarded = 0
        self.invalid_streak = 0

    # SB3 (MaskablePPO) fragt die Maske hier ab.
    def action_masks(self) -> np.ndarray:
        return self.mask

    def set_shaping(self, scale: float) -> None:
        self.shaping_scale = float(max(0.0, min(1.0, scale)))

    def set_opponent_fn(self, fn) -> None:
        self.opponent_fn = fn

    def reset(self, *, seed: int | None = None, options: dict | None = None):
        super().reset(seed=seed)
        options = options or {}
        if seed is not None:
            # Gleicher Seed = gleiche Partie, gleiche Sitzwahl.
            self.rng = random.Random(seed)
            self.next_seed = seed
        if "game_seed" in options:
            game_seed = int(options["game_seed"])
        else:
            game_seed = self.next_seed
            if self.seed_limit is not None and game_seed >= self.seed_limit:
                raise RuntimeError(f"Trainings-Seed {game_seed} erreicht den Messbereich ab {self.seed_limit}")
        self.next_seed = game_seed + 1
        self.learner = options.get("learner", self.rng.randrange(self.seats))
        opp = list(options.get("opponents") or self.opponent_fn())
        self.opponents = {}
        bots = []
        k = 0
        for s in range(self.seats):
            if s == self.learner:
                bots.append(False)
                continue
            self.opponents[s] = opp[k]
            bots.append(opp[k] == "bot")
            k += 1
        self.state = self.conn.call({"cmd": "reset", "seed": int(game_seed), "peoples": options.get("peoples"), "bots": bots})
        self._run_opponents()
        self.last_vp = self.state["vp"][self.learner]
        self.last_discarded = self.state["discarded"][self.learner]
        self.invalid_streak = 0
        obs, self.mask = decode(self.state, self.obs_size, self.n_actions)
        return obs, self._info()

    def _run_opponents(self) -> None:
        while not self.state["done"] and self.state["actor"] != self.learner:
            seat = self.state["actor"]
            obs, mask = decode(self.state, self.obs_size, self.n_actions)
            a = self.cache.act(self.opponents[seat], obs, mask)
            self.state = self.conn.call({"cmd": "step", "action": a})

    def step(self, action: int):
        self.state = self.conn.call({"cmd": "step", "action": int(action)})
        shaping = 0.0
        if self.state["invalid"]:
            shaping += R_INVALID
            self.invalid_streak += 1
        else:
            self.invalid_streak = 0
            self._run_opponents()
        s = self.state
        vp = s["vp"][self.learner]
        if vp > self.last_vp:
            shaping += R_VP_GAIN * (vp - self.last_vp)
        elif vp < self.last_vp:
            shaping += R_VP_LOSS * (self.last_vp - vp)
        self.last_vp = vp
        lost = s["discarded"][self.learner] - self.last_discarded
        self.last_discarded = s["discarded"][self.learner]
        shaping += R_DISCARD * lost
        reward = self.shaping_scale * shaping
        terminated = bool(s["done"] and not s["truncated"])
        truncated = bool(s["truncated"]) or self.invalid_streak >= MAX_INVALID
        if terminated:
            reward += placement_reward(s["vp"], self.learner, s["winner"])
        obs, self.mask = decode(s, self.obs_size, self.n_actions, self.learner)
        if truncated and not s["done"]:
            self.mask = np.zeros(self.n_actions, bool)
        return obs, reward, terminated, truncated, self._info()

    def _info(self) -> dict:
        s = self.state
        info = {"learner": self.learner, "people": s["peoples"][self.learner], "turn": s["turn"],
                "all_bots": all(o == "bot" for o in self.opponents.values())}
        if s.get("done"):
            info["won"] = s["winner"] == self.learner
            info["winner_people"] = s["peoples"][s["winner"]] if s["winner"] >= 0 else ""
        return info

    def close(self) -> None:
        self.conn.close()
