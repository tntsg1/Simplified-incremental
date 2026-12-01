"""The nuclear strike's own recordings (TODO 379), cut from the Sonniss pool.

nuke_siren: a mechanical siren winding up to its peak and falling away (South African Sirens,
  Siren_ST 10, 0.25-4.35 s: the clean wail before it changes pattern). The game plays it pitched
  down (.72) so it reads as a civil-defence air-raid siren.
nuke_silo: the silo doors opening as the warhead leaves (Spacecraft Bay Door, Lock Down Large).

Only these keys are written and merged into assets/audio/sfx/sfx_manifest.json (see
sfx_overclock_export.py for why sfx_design.py's main() is not used).

Usage: G:/audio_library/venv/Scripts/python.exe tools/sfx_nuke.py [probe]
"""
import glob
import json
import os
import sys

import numpy as np
import soundfile as sf

POOL = "G:/audio_library/sonniss/files"
SFX = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "sfx")
SR = 48000
SIREN = "Siren_ST 10.wav"
DOOR = "Spacecraft_Bay Door_Lock Down_Large_01.wav"


def load(name):
    path = glob.glob(os.path.join(POOL, "**", name), recursive=True)[0]
    x, sr = sf.read(path, always_2d=True)
    x = x.mean(1)
    if sr != SR:
        t = np.arange(int(len(x) * SR / sr)) / SR
        x = np.interp(t, np.arange(len(x)) / sr, x)
    return x


def envelope(x):
    hop = int(SR * .1)
    return " ".join(f"{20 * np.log10(np.sqrt((x[i:i + hop] ** 2).mean()) + 1e-9):.0f}" for i in range(0, len(x) - hop, hop))


def cut(x, start, end, fade_in=.03, fade_out=.4, peak_db=-1.0):
    y = x[int(start * SR):int(end * SR)].copy()
    n_in, n_out = int(fade_in * SR), int(fade_out * SR)
    y[:n_in] *= np.linspace(0, 1, n_in)
    y[-n_out:] *= np.linspace(1, 0, n_out) ** 2
    return y / (np.abs(y).max() + 1e-9) * 10 ** (peak_db / 20)


def main():
    siren = load(SIREN)
    door = load(DOOR)
    if len(sys.argv) > 1 and sys.argv[1] == "probe":
        print("DOOR", len(door) / SR, envelope(door))
        return
    out = {"nuke_siren": cut(siren, .25, 4.35, .05, .6), "nuke_silo": cut(door, 0.0, 1.25, .005, .45, -2.0)}
    manifest_path = os.path.join(SFX, "sfx_manifest.json")
    counts = json.load(open(manifest_path, encoding="utf-8"))
    for key, y in out.items():
        sf.write(os.path.join(SFX, f"{key}_0.ogg"), y, SR, format="OGG", subtype="VORBIS")
        counts[key] = 1
        print("SFX", key, round(len(y) / SR, 2), "s")
    json.dump(counts, open(manifest_path, "w", encoding="utf-8"), indent=1, sort_keys=True)


if __name__ == "__main__":
    main()
