"""Tunes data/difficulty.json (threat toughness per chapter and wave, and each colossus).

Runs tests/difficulty_probe.gd with the sharp player (Circuit chips lit as they open, the
ultimate fired when charged) on several seeds in parallel, then moves every cell of the table
towards its target and repeats:
  waves 1-3   lowest defense health 40-65 %
  waves 4-7   lowest defense health 12-35 %  (only just holding)
  wave 10     lowest defense health 12-35 %
  waves 8-9   tuned like the tight waves, then shipped CRUSH times weaker (the 1-2 minute crush)
  colossus    downed at about 85 % of its window
A failure anywhere backs that cell off. Chapter 1 (the city tutorial) is left alone.

  python tools/tune_difficulty.py rounds [seeds...]      (tunes, writes data/difficulty.json)
  python tools/tune_difficulty.py check <doom> <none|user> <strong|weak> [seeds...]
"""
import json
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), ".."))
GODOT = "E:/godot/godot47/Godot_v4.7-stable_win64_console.exe"
TABLE = os.path.join(ROOT, "data", "difficulty.json")
WORK = "G:/skyguard_balance/tune"
SEEDS = [4262026, 9294, 71491, 1337, 2024, 555]
CRUSH = 0.04
BANDS = {w: (40, 65) for w in (1, 2, 3)}
BANDS.update({w: (12, 35) for w in (4, 5, 6, 7, 8, 9, 10)})
BOSS_TARGET = 0.85
LINE = re.compile(r"CH\s+(\d+) fails=(\d+) (\[.*?\]) .*?low=(-?\d+) \[([-\d ]+)\] boss=([\d.]+)")


def run(table_path, doom, nodes, seed, style):
    env = dict(os.environ, SG_TABLE=table_path)
    out = subprocess.run([GODOT, "--headless", "--path", ROOT, "-s", "res://tests/difficulty_probe.gd", "--", str(doom), nodes, str(seed), "10", style],
                         env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=3600).stdout
    chapters = {}
    for m in LINE.finditer(out):
        ch = int(m.group(1))
        chapters[ch] = {"fails": json.loads(m.group(3)), "lows": [int(x) for x in m.group(5).split()], "boss": float(m.group(6))}
    stuck = re.search(r"PROBE_STUCK stage=(\d+)", out)
    if stuck:
        chapters[int(stuck.group(1))] = {"stuck": True}
    return chapters


def sweep(table, doom=0, nodes="none", style="strong", seeds=SEEDS, tag="t"):
    os.makedirs(WORK, exist_ok=True)
    path = os.path.join(WORK, f"{tag}.json").replace("\\", "/")
    json.dump(table, open(path, "w"), indent=1)
    with ThreadPoolExecutor(len(seeds)) as pool:
        return list(pool.map(lambda s: run(path, doom, nodes, s, style), seeds))


def shipped(margin):
    # The tight table with waves 8-9 made the crush.
    t = json.loads(json.dumps(margin))
    for s in range(1, 10):
        for w in (8, 9):
            t["waves"][s][w - 1] = round(margin["waves"][s][w - 1] * CRUSH, 4)
    return t


def tune(rounds, seeds):
    state = json.load(open(TABLE))
    margin = state.get("margin") or {"waves": state["waves"], "boss": state["boss"]}
    for r in range(rounds):
        print(f"(round {r} starting)", flush=True)
        results = sweep(shipped(margin) if r >= rounds - 2 else margin, seeds=seeds, tag=f"round{r}")
        crush_round = r >= rounds - 2
        print(f"== round {r} ({'with crush' if crush_round else 'all tight'})")
        for s in range(1, 10):
            ch = s + 1
            rows = [res[ch] for res in results if ch in res and not res[ch].get("stuck")]
            stuck = sum(1 for res in results if ch in res and res[ch].get("stuck"))
            row = margin["waves"][s]
            notes = []
            for w in range(1, 11):
                if crush_round and w in (8, 9):
                    continue
                failed = stuck + sum(1 for x in rows if str(w) in x["fails"])
                lows = [x["lows"][w - 1] for x in rows if x["lows"][w - 1] >= 0]
                if failed:
                    row[w - 1] /= 1.5
                    notes.append(f"w{w}:F")
                    continue
                if not lows:
                    continue
                low = min(lows)
                lo, hi = BANDS[w]
                if low >= 100:
                    row[w - 1] *= 3.0
                elif low > hi:
                    row[w - 1] *= 1.0 + 1.6 * (low - hi) / 100.0
                elif low < lo:
                    row[w - 1] *= 0.85
                notes.append(f"w{w}:{low}")
            boss_failed = stuck + sum(1 for x in rows if "B" in x["fails"])
            ratios = [x["boss"] for x in rows if x["boss"] > 0]
            if boss_failed:
                margin["boss"][s] /= 1.4
                notes.append("B:F")
            elif ratios:
                ratio = max(ratios)
                margin["boss"][s] *= min(8.0, max(0.6, (BOSS_TARGET / max(ratio, 0.01)) ** 0.9))
                notes.append(f"B:{ratio:.2f}")
            fails = sum(len(x["fails"]) for x in rows)
            print(f"CH{ch:2d} fails={fails} stuck={stuck} " + " ".join(notes), flush=True)
            margin["waves"][s] = [round(v, 4) for v in row]
            margin["boss"][s] = round(margin["boss"][s], 4)
        out = shipped(margin)
        out["margin"] = margin
        out["note"] = state.get("note", "")
        json.dump(out, open(TABLE, "w"), indent=1)


def check(doom, nodes, style, seeds):
    table = json.load(open(TABLE))
    results = sweep({"waves": table["waves"], "boss": table["boss"]}, doom, nodes, style, seeds, tag=f"check_{doom}_{nodes}_{style}")
    print(f"== check doom={doom} nodes={nodes} style={style} seeds={len(seeds)}")
    for ch in range(1, 11):
        rows = [res[ch] for res in results if ch in res and not res[ch].get("stuck")]
        stuck = sum(1 for res in results if ch in res and res[ch].get("stuck"))
        fails = [len(x["fails"]) for x in rows]
        lows = [min(x["lows"]) for x in rows]
        boss = [x["boss"] for x in rows]
        crush = [max(x["lows"][7], 0) for x in rows]
        print(f"CH{ch:2d} fails avg={sum(fails) / max(1, len(fails)):.2f} {fails} stuck={stuck} lowest={lows} w8-9 low={[min(x['lows'][7], x['lows'][8]) for x in rows]} boss={boss}")


if __name__ == "__main__":
    if sys.argv[1] == "check":
        check(int(sys.argv[2]), sys.argv[3], sys.argv[4], [int(x) for x in sys.argv[5:]] or SEEDS)
    else:
        tune(int(sys.argv[1]), [int(x) for x in sys.argv[2:]] or SEEDS)
