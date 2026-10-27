"""Tunes data/difficulty.json from three numbers per chapter instead of a hundred loose cells.

Per-cell tuning (tools/tune_difficulty.py) chased noise: waves run into each other (leftovers of
one wave breach in the next) and an early failure reshapes the chapter's economy, so cells swung
back and forth. Here each chapter (2-10) is
    toughness(w) = 10^H * g^(w-1) / 3^(w-1) * SHAPE[w]       (base HP already grows 3x a wave)
    colossus      = B
SHAPE eases in over waves 1-3, holds 4-7 and 10, and makes 8-9 the crush. H and g start from a
log-linear fit of the per-cell margins; then H and B are bisected for the sharp player
(tests/difficulty_probe.gd, 6 seeds): no failure, yet the lowest defense in the tight waves
falls to 10-35 %, and the colossus falls at about 85 % of its window.

  python tools/tune_difficulty2.py fit            (initial H, g from the margins in the table)
  python tools/tune_difficulty2.py tune <rounds>  (bisects H and B, writes data/difficulty.json)
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from tune_difficulty import SEEDS, TABLE, sweep  # noqa: E402

PARAMS = os.path.join(os.path.dirname(TABLE), "difficulty_params.json")
SHAPE = [0.35, 0.5, 0.7, 1.0, 1.0, 1.0, 1.0, 0.04, 0.04, 1.0]
TIGHT = (4, 5, 6, 7, 10)
LOW_BAND = (10, 35)
BOSS_TARGET = 0.85


def table(params):
    waves = [[1.0] * 10]
    boss = [1.0]
    for s in range(1, 10):
        p = params[str(s)]
        early = 10 ** p.get("E", 0.0)  # waves 1-3 have their own offset: firepower is still building
        waves.append([round(10 ** p["H"] * p["g"] ** (w - 1) / 3.0 ** (w - 1) * SHAPE[w - 1] * (early if w <= 3 else 1.0), 6) for w in range(1, 11)])
        boss.append(round(p["B"], 4))
    return {"waves": waves, "boss": boss}


def fit():
    margin = json.load(open(TABLE))["margin"]
    params = {}
    for s in range(1, 10):
        xs, ys = [], []
        for w in (4, 5, 6, 7, 10):
            xs.append(w - 1)
            ys.append(math.log10(margin["waves"][s][w - 1] * 3.0 ** (w - 1)))
        n = len(xs)
        mx, my = sum(xs) / n, sum(ys) / n
        slope = sum((x - mx) * (y - my) for x, y in zip(xs, ys)) / sum((x - mx) ** 2 for x in xs)
        slope = max(0.0, slope)  # never make a chapter easier as it goes on
        params[str(s)] = {"H": round(my - slope * mx, 3), "g": round(10 ** slope, 3), "B": margin["boss"][s], "step": 0.4, "last": 0, "bstep": 0.3, "blast": 0}
        print(f"CH{s + 1:2d} H={params[str(s)]['H']:.2f} g={params[str(s)]['g']:.2f} B={params[str(s)]['B']:.1f}")
    json.dump(params, open(PARAMS, "w"), indent=1)


def tune(rounds):
    params = json.load(open(PARAMS))
    for r in range(rounds):
        results = sweep(table(params), tag=f"bis{r}")
        print(f"== round {r}", flush=True)
        for s in range(1, 10):
            ch = s + 1
            p = params[str(s)]
            rows = [res[ch] for res in results if ch in res]
            fails = sum(len(x["fails"]) for x in rows)
            wave_fails = sum(1 for x in rows for f in x["fails"] if f not in ("B", "1", "2", "3"))
            early_fails = sum(1 for x in rows for f in x["fails"] if f in ("1", "2", "3"))
            early_lows = [x["lows"][w - 1] for x in rows for w in (1, 2, 3) if x["lows"][w - 1] >= 0]
            if early_fails:
                p["E"] = round(p.get("E", 0.0) - 0.35, 4)
            elif early_lows and min(early_lows) > 60 and p.get("E", 0.0) < 0.0:
                p["E"] = round(min(0.0, p.get("E", 0.0) + 0.15), 4)
            lows = [x["lows"][w - 1] for x in rows for w in TIGHT if x["lows"][w - 1] >= 0]
            low = min(lows) if lows else 100
            # Waves: down on any failure, up while the defense never got low.
            move = -1 if wave_fails else (1 if low > LOW_BAND[1] else (-1 if low < LOW_BAND[0] else 0))
            if move:
                if p["last"] and move != p["last"]:
                    p["step"] = max(0.03, p["step"] / 2)
                p["H"] = round(p["H"] + move * p["step"], 4)
                p["last"] = move
            # Colossus: proportional while it falls, back off on a failure.
            boss_failed = sum(1 for x in rows for f in x["fails"] if f == "B")
            ratios = [x["boss"] for x in rows if x["boss"] > 0]
            if boss_failed:
                p["B"] = round(p["B"] / 1.35, 4)
            elif ratios:
                p["B"] = round(p["B"] * min(2.5, max(0.7, BOSS_TARGET / max(max(ratios), 0.02))), 4)
            print(f"CH{ch:2d} fails={fails} (boss {boss_failed}) low={low} boss={max(ratios) if ratios else 0:.2f} early={early_fails} -> H={p['H']:.2f} E={p.get('E', 0.0):.2f} step={p['step']:.2f} B={p['B']:.1f}", flush=True)
        json.dump(params, open(PARAMS, "w"), indent=1)
        out = table(params)
        out["note"] = "Threat toughness per chapter (row) and wave (column), and each chapter's colossus. Built by tools/tune_difficulty2.py from data/difficulty_params.json; never touches income."
        json.dump(out, open(TABLE, "w"), indent=1)


if __name__ == "__main__":
    if sys.argv[1] == "fit":
        fit()
    else:
        tune(int(sys.argv[2]))
