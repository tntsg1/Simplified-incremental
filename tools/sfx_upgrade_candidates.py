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

LATCH = "Deep Mechanism Latch Button Nearfield Thunk"
HIGHTECH = "click_high_tech_mechanical_007"
IGNITION = "click_ignition_002"
BULKHEAD = "steel bulkhead hit, low 01"
WARBLE = "Ambient_Warble_Powerup_03"
EROSION = "Bit_Erosion_Blast_Powerup_01"
RELOAD = "Reload Compact O 01"
SERVO = "set57,camera mechanics"
THICK = "set34,mechanical,subtle"
GEARS = "click_complex_011"
COUNTER = "UIData_Counter mid 54"

CANDIDATES = {
    "a": {"note": "锁定接通：深沉机械锁扣 + 高科技按钮 + 低沉钢板撞击 + 一点电能余韵", "len": .8, "pitches": [0, 1, -1], "room": .2,
          "layers": [{"src": LATCH, "len": .38, "gain": 0, "snap": True},
                     {"src": HIGHTECH, "len": .3, "gain": -4, "snap": True},
                     {"src": BULKHEAD, "len": .6, "gain": -9, "lp": 1400, "snap": True},
                     {"src": WARBLE, "off": 1.35, "len": .45, "gain": -14, "delay": .02, "fade_in": .03}]},
    "b": {"note": "上膛充能：科幻武器上膛 + 伺服机构咔哒 + 低沉钢板撞击", "len": .75, "pitches": [0, 1, -1], "room": .18,
          "layers": [{"src": RELOAD, "off": .95, "len": .55, "gain": 0, "snap": True},
                     {"src": BULKHEAD, "len": .55, "gain": -10, "lp": 1200, "snap": True},
                     {"src": SERVO, "len": .45, "gain": -8, "delay": .05}]},
    "c": {"note": "能量注入：电能上升冲到顶点，接上机械锁扣 + 精密齿轮", "len": .95, "pitches": [0, 1, -1], "room": .22,
          "layers": [{"src": EROSION, "off": 1.55, "len": .45, "gain": -2, "fade_in": .06},
                     {"src": LATCH, "len": .38, "gain": -1, "delay": .36, "snap": True},
                     {"src": GEARS, "len": .25, "gain": -9, "delay": .38, "snap": True},
                     {"src": BULKHEAD, "len": .5, "gain": -12, "lp": 1100, "delay": .36, "snap": True}]},
    "d": {"note": "精密仪器：厚实明亮的机械键 + 精密齿轮 + 点火开关 + 一点计数器电子声", "len": .55, "pitches": [0, 2, -1], "room": .14,
          "layers": [{"src": THICK, "len": .45, "gain": 0, "snap": True},
                     {"src": GEARS, "len": .25, "gain": -6, "delay": .03, "snap": True},
                     {"src": IGNITION, "len": .2, "gain": -8, "snap": True},
                     {"src": COUNTER, "off": 1.3, "len": .3, "gain": -12, "delay": .04}]},
}


def main():
    os.makedirs(OUT, exist_ok=True)
    listing = {"current": {"note": "现在的升级音效（按钮琶音 + 玻璃点击）", "files": []}}
    for v in range(3):
        name = f"current_{v}.ogg"
        shutil.copy(os.path.join(SFX, f"upgrade_{v}.ogg"), os.path.join(OUT, name))
        listing["current"]["files"].append(name)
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
    json.dump(listing, open(os.path.join(OUT, "listing.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
