"""Tunes data/difficulty.json one chapter at a time, each from the snapshot where the sharp player
(tests/difficulty_probe.gd, 6 seeds) begins it.

Tuning every chapter at once (tools/tune_difficulty2.py) never settled: a change in one chapter
reshaped every chapter after it. Here chapter k is bisected alone, from the same opening state,
until it holds: then the runs' closing snapshots open chapter k+1. Per chapter (2-10):
    E  waves 1-3   (firepower is still building; lowest defense 25-60 %, an opening threat
                    never tougher than a wave-4 one)
    H  waves 4-7   (lowest defense 10-35 %: only just holding)
    T  wave 10     (lowest defense 10-35 %)
    B  colossus    (falls at about 85 % of its window in the slowest seed)
Waves 8-9 are the crush (SHAPE in tune_difficulty2.py). Any failure backs its group off.

  python tools/tune_difficulty3.py [first_chapter] [last_chapter]
"""
import json
import math
import os
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, os.path.dirname(__file__))
from tune_difficulty import GODOT, ROOT, SEEDS, TABLE  # noqa: E402
from tune_difficulty2 import PARAMS, SHAPE  # noqa: E402

WORK = "G:/skyguard_balance/seq"
LINE = re.compile(r"CH\s+(\d+) fails=(\d+) (\[.*?\]) .*?low=(-?\d+) \[([-\d ]+)\] boss=([\d.]+) bleft=([\d.]+)")
BANDS = {"E": (25, 60), "H": (10, 35), "T": (10, 35)}
WAVES = {"E": (1, 2, 3), "H": (4, 5, 6, 7), "T": (10,)}
SPILL = {"H": ("8", "9")}  # a failure in the crush is wave 7's leftovers breaking through
BOSS_TARGET = 0.85
BOSS_OK = (0.72, 0.95)
TRIES = 14


def table(params):
    waves = [[1.0] * 10]
    boss = [1.0]
    for s in range(1, 10):
        p = params[str(s)]
        row = []
        for w in range(1, 11):
            v = 10 ** p["H"] * p["g"] ** (w - 1) / 3.0 ** (w - 1) * SHAPE[w - 1]
            if w <= 3:
                v *= 10 ** p.get("E", 0.0)
            if w == 10:
                v *= 10 ** p.get("T", 0.0)
            row.append(round(v, 6))
        waves.append(row)
        boss.append(round(p["B"], 4))
    return {"waves": waves, "boss": boss}


def snap(seed, ch):
    return f"{WORK}/s{seed}_{ch}.json"


def run(table_path, seed, ch, start):
    env = dict(os.environ, SG_TABLE=table_path, SG_SAVE=f"{WORK}/try{seed}")
    if start:
        env["SG_FROM"] = snap(seed, ch)
    out = subprocess.run([GODOT, "--headless", "--path", ROOT, "-s", "res://tests/difficulty_probe.gd", "--", "0", "none", str(seed), str(ch), "strong"],
                         env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=3600).stdout
    for m in LINE.finditer(out):
        if int(m.group(1)) == ch:
            return {"fails": json.loads(m.group(3)), "lows": [int(x) for x in m.group(5).split()], "boss": float(m.group(6)), "bleft": float(m.group(7))}
    return None


def trial(params, ch, tag):
    path = f"{WORK}/{tag}.json"
    json.dump(table(params), open(path, "w"))
    with ThreadPoolExecutor(len(SEEDS)) as pool:
        return list(pool.map(lambda s: run(path, s, ch, ch > 1), SEEDS))


def promote(ch):
    # The trial's closing snapshots open the next chapter.
    for seed in SEEDS:
        shutil.copy(f"{WORK}/try{seed}_{ch + 1}.json", snap(seed, ch + 1))


def log(text):
    print(text, flush=True)
    with open(f"{WORK}/log.txt", "a", encoding="utf-8") as f:
        f.write(text + "\n")


def tune_chapter(params, ch):
    p = params[str(ch - 1)]
    p.setdefault("T", 0.0)
    p.setdefault("E", 0.0)
    # An opening threat is never tougher than a wave-4 one (deaths belong to waves 4-7 and the colossus).
    e_cap = round(math.log10(p["g"] / SHAPE[2]), 4)
    p["E"] = min(p["E"], e_cap)
    state = {k: {"step": 0.2, "last": 0} for k in ("E", "H", "T")}
    best = None
    for t in range(TRIES):
        ran = json.loads(json.dumps(params))
        rows = [r for r in trial(params, ch, f"ch{ch}_{t}") if r]
        if len(rows) < len(SEEDS):
            log(f"CH{ch} try {t}: {len(SEEDS) - len(rows)} runs gave no result")
        fails = [f for r in rows for f in r["fails"]]
        settled = True
        notes = []
        for key in ("E", "H", "T"):
            waves = WAVES[key]
            failed = any(f in [str(w) for w in waves] + list(SPILL.get(key, ())) for f in fails)
            lows = [r["lows"][w - 1] for r in rows for w in waves if r["lows"][w - 1] >= 0]
            low = min(lows) if lows else 100
            lo, hi = BANDS[key]
            move = -1 if failed else (1 if low > hi else (-1 if low < lo else 0))
            if key == "E" and move > 0 and p["E"] >= e_cap:
                move = 0  # already as tough as the cap allows
            s = state[key]
            if move and not (move > 0 and s["step"] <= 0.025 and s["last"] < 0):
                if s["last"] and move != s["last"]:
                    s["step"] = max(0.025, s["step"] / 2)
                p[key] = round(p[key] + move * s["step"], 4)
                if key == "E":
                    p[key] = min(p[key], e_cap)
                s["last"] = move
                settled = False
            notes.append(f"{key}:{'F' if failed else low}")
        boss_failed = [r["bleft"] for r in rows if "B" in r["fails"]]
        ratios = [r["boss"] for r in rows if r["boss"] > 0]
        ratio = max(ratios) if ratios else 0.0
        old_b = p["B"]
        if boss_failed:
            p["B"] = round(p["B"] * max(0.3, (1.0 - max(boss_failed)) * BOSS_TARGET), 4)
            settled = False
        elif ratios and not BOSS_OK[0] <= ratio <= BOSS_OK[1]:
            p["B"] = round(p["B"] * min(2.5, max(0.5, BOSS_TARGET / max(ratio, 0.02))), 4)
            settled = False
        notes.append(f"B:{'F%.2f' % max(boss_failed) if boss_failed else '%.2f' % ratio}")
        clean = not fails and len(rows) == len(SEEDS)
        log(f"CH{ch} try {t}: fails={len(fails)} {sorted(fails)} {' '.join(notes)} -> E={p['E']:.3f} H={p['H']:.3f} T={p['T']:.3f} B={old_b:.2f}->{p['B']:.2f}")
        if clean:
            # Remember the latest clean setting (the one this trial ran) and where it ended.
            best = {"params": ran[str(ch - 1)], "tried": t}
            for seed in SEEDS:
                if os.path.exists(f"{WORK}/try{seed}_{ch + 1}.json"):  # the last chapter ends the campaign
                    shutil.copy(f"{WORK}/try{seed}_{ch + 1}.json", f"{WORK}/best{seed}_{ch + 1}.json")
        if clean and settled:
            log(f"CH{ch} settled at try {t}")
            break
    return best


def main():
    first = int(sys.argv[1]) if len(sys.argv) > 1 else 1
    last = int(sys.argv[2]) if len(sys.argv) > 2 else 10
    os.makedirs(WORK, exist_ok=True)
    params = json.load(open(PARAMS))
    for ch in range(first, last + 1):
        if ch == 1:
            # The city tutorial is left alone: just record where chapter 2 begins.
            trial(params, 1, "ch1")
            promote(1)
            log("CH1 snapshots saved")
            continue
        best = tune_chapter(params, ch)
        if best is None:
            log(f"CH{ch}: no clean trial; keeping the last setting")
            promote(ch)
        else:
            # Ship exactly the clean setting that was run, and continue from its snapshots.
            for seed in SEEDS:
                if os.path.exists(f"{WORK}/best{seed}_{ch + 1}.json"):
                    shutil.copy(f"{WORK}/best{seed}_{ch + 1}.json", snap(seed, ch + 1))
            params[str(ch - 1)] = best["params"]
            log(f"CH{ch} ships the clean setting of try {best['tried']}")
        json.dump(params, open(PARAMS, "w"), indent=1)
        out = table(params)
        out["note"] = "Threat toughness per chapter (row) and wave (column), and each chapter's colossus. Built chapter by chapter by tools/tune_difficulty3.py from data/difficulty_params.json; never touches income."
        json.dump(out, open(TABLE, "w"), indent=1)


if __name__ == "__main__":
    main()
