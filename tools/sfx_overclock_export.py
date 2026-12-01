"""Write the picked overclock sounds into the game (tools/sfx_overclock_specs.py PICKS).

Only these keys are rendered and only their counts are merged into
assets/audio/sfx/sfx_manifest.json: sfx_design.py's main() rebuilds that manifest from its own
preview list, which does not know the AI-made and siege sounds, so it is not used here.

Run with the G: venv:
  G:/audio_library/venv/Scripts/python.exe tools/sfx_overclock_export.py
"""
import json
import os
import sys

import soundfile as sf

sys.path.insert(0, os.path.dirname(__file__))
from sfx_design import SR, render  # noqa: E402
from sfx_overclock_specs import PICKS  # noqa: E402

SFX = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "sfx")


def main():
    manifest_path = os.path.join(SFX, "sfx_manifest.json")
    counts = json.load(open(manifest_path, encoding="utf-8"))
    for key, spec in PICKS.items():
        spec = dict(spec)
        spec.setdefault("group", "reward")
        for v in range(3):
            sf.write(os.path.join(SFX, f"{key}_{v}.ogg"), render(spec, v), SR, format="OGG", subtype="VORBIS")
        counts[key] = 3
        print("SFX", key, 3)
    json.dump(counts, open(manifest_path, "w", encoding="utf-8"), indent=1, sort_keys=True)


if __name__ == "__main__":
    main()
