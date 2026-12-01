"""Audition files for the overclock sounds (tools/sfx_overclock_specs.py).

Writes build/sfx_preview/overclock/: each candidate on its own (3 variants), plus short scenes
built from the game's own gun sounds so the choice is heard in place: the gun at its usual
rate, then overclocked (twice as fast, pitched up a little, with each tail candidate), and a
whole run of switch on -> overclocked burst -> switch off. Also the old rattle for comparison.

Run with the G: venv:
  G:/audio_library/venv/Scripts/python.exe tools/sfx_overclock_candidates.py
"""
import json
import os
import shutil
import sys

import numpy as np
import soundfile as sf
from scipy.signal import resample_poly

sys.path.insert(0, os.path.dirname(__file__))
from sfx_design import SR, render  # noqa: E402
from sfx_overclock_specs import OFF, ON, TAIL  # noqa: E402

OUT = os.path.join(os.path.dirname(__file__), "..", "build", "sfx_preview", "overclock")
SFX = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "sfx")
PITCH = 1.5  # semitones the guns rise while overclocked


def read(path):
    data, sr = sf.read(path, always_2d=True, dtype="float32")
    if data.shape[1] == 1:
        data = np.repeat(data, 2, 1)
    if sr != SR:
        data = resample_poly(data, SR, sr, axis=0).astype(np.float32)
    return data


def pitched(data, semis):
    # Faster playback: higher and shorter, as the game's pitch_scale does it.
    up, down = 1000, int(round(1000 * 2 ** (semis / 12)))
    return resample_poly(data, up, down, axis=0).astype(np.float32)


def place(mix, clip, at, gain_db=0.0):
    start = int(at * SR)
    end = min(len(mix), start + len(clip))
    if end > start:
        mix[start:end] += clip[:end - start] * 10 ** (gain_db / 20)


def burst(shots, gap, seconds, tail=None, semis=0.0, offset=0.0, mix=None):
    mix = np.zeros((int(SR * (offset + seconds + 1.0)), 2), np.float32) if mix is None else mix
    t, i = 0.0, 0
    while t < seconds:
        shot = shots[i % len(shots)]
        place(mix, pitched(shot, semis) if semis else shot, offset + t, -2.0)
        if tail is not None:
            place(mix, tail[i % len(tail)], offset + t + .035, -9.0)
        t += gap
        i += 1
    return mix


def save(name, mix):
    peak = np.max(np.abs(mix)) + 1e-9
    if peak > .95:
        mix = mix / peak * .95
    sf.write(os.path.join(OUT, name), mix, SR, format="OGG", subtype="VORBIS")
    return name


def main():
    os.makedirs(OUT, exist_ok=True)
    listing = {}
    shutil.copy(os.path.join(SFX, "rapid_loop_0.ogg"), os.path.join(OUT, "old_rattle.ogg"))
    listing["old"] = {"note": "现在的“咔啦咔啦”（被嫌难听的那条）", "files": ["old_rattle.ogg"]}
    rendered = {}
    for group in (ON, OFF, TAIL):
        for key, spec in group.items():
            spec = dict(spec)
            spec.setdefault("group", "reward")
            clips = [render(spec, v) for v in range(3)]
            rendered[key] = clips
            listing[key] = {"note": spec["note"], "files": [save(f"{key}_{v}.ogg", c) for v, c in enumerate(clips)]}
            print("CAND", key)
    # In place: the city's missile silo at its usual rate, then overclocked with each tail.
    shots = [read(os.path.join(SFX, f"w0_fire_{v}.ogg")) for v in range(3)]
    listing["scene_normal"] = {"note": "对照：平时的射速（炮声原样）", "files": [save("scene_normal.ogg", burst(shots, .34, 2.4))]}
    listing["scene_fast_plain"] = {"note": "超频：射速翻倍、炮声升高一点，不加尾音", "files": [save("scene_fast_plain.ogg", burst(shots, .17, 2.4, semis=PITCH))]}
    for key in TAIL:
        listing["scene_fast_" + key] = {"note": "超频：射速翻倍、炮声升高一点 + " + TAIL[key]["note"],
                                        "files": [save(f"scene_fast_{key}.ogg", burst(shots, .17, 2.4, rendered[key], PITCH))]}
    # The whole run, with the first of each: switch on, overclocked burst, switch off.
    for on_key in ON:
        for off_key in OFF:
            mix = np.zeros((int(SR * 4.6), 2), np.float32)
            place(mix, rendered[on_key][0], 0.0)
            burst(shots, .17, 2.6, rendered["tail_a"], PITCH, offset=.55, mix=mix)
            place(mix, rendered[off_key][0], 3.25)
            name = f"run_{on_key}_{off_key}.ogg"
            listing["run_" + on_key + "_" + off_key] = {"note": f"整段：{ON[on_key]['note']} → 超频连射 → {OFF[off_key]['note']}", "files": [save(name, mix)]}
    json.dump(listing, open(os.path.join(OUT, "listing.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("DONE", len(listing))


if __name__ == "__main__":
    main()
