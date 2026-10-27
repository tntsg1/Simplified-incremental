"""Candidates for the Defense Circuit's upgrade sound (the user found the old one flat).

Real recordings only (no synth layers, by request): each candidate stacks a click that says
"it locked in", a body that gives it weight and a short tail. Rendered through sfx_design's
master chain at the reward loudness. Writes build/sfx_preview/upgrade/<letter>_<n>.ogg and the
current sound for comparison.

Run with the G: venv:
  G:/audio_library/venv/Scripts/python.exe tools/sfx_upgrade_candidates.py
"""
import json
import os
import shutil
import sys

import soundfile as sf

sys.path.insert(0, os.path.dirname(__file__))
from sfx_design import SR, render  # noqa: E402

OUT = os.path.join(os.path.dirname(__file__), "..", "build", "sfx_preview", "upgrade")
SFX = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "sfx")

from sfx_upgrade_specs import CANDIDATES  # noqa: E402


def main():
    os.makedirs(OUT, exist_ok=True)
    listing = {"current": {"note": "现在的升级音效（按钮琶音 + 玻璃点击）", "files": []}}
    for v in range(3):
        name = f"current_{v}.ogg"
        shutil.copy(os.path.join(SFX, f"upgrade_{v}.ogg"), os.path.join(OUT, name))
        listing["current"]["files"].append(name)
    # L: no blend, the game takes turns through the three originals (D, I, G).
    listing["l"] = {"note": "轮换：不混在一起，每次升级轮流播放 D、I、G 三个原版", "files": []}
    for letter, spec in CANDIDATES.items():
        spec = dict(spec)
        spec.setdefault("group", "reward")
        files = []
        for v in range(3):
            name = f"{letter}_{v}.ogg"
            sf.write(os.path.join(OUT, name), render(spec, v), SR, format="OGG", subtype="VORBIS")
            files.append(name)
        listing[letter] = {"note": spec["note"], "files": files}
        print("CAND", letter, len(files))
    listing["l"]["files"] = ["d_0.ogg", "i_0.ogg", "g_0.ogg"]
    json.dump(listing, open(os.path.join(OUT, "listing.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
