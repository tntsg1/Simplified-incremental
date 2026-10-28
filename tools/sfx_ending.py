"""The ending's sounds, cut only from Sonniss library recordings (no synthesis layers).

The cycle: two branes collide (bang), the universe flies apart and falls back (crunch, built
from reversed explosions and thunder), the singularity bursts again (bang2); the camera flies
down through the scales (whoosh), each colossus breaks (shatter), and the first meteor falls on
the city (meteor, cut dead at the hard cut to black). Fireworks are real fireworks.

  G:/audio_library/venv/Scripts/python.exe tools/sfx_ending.py
Writes assets/audio/sfx/ending_*_<n>.ogg and merges their variant counts into sfx_manifest.json.
"""
import json
import os
import sys

import soundfile as sf

sys.path.insert(0, os.path.dirname(__file__))
import sfx_design as D  # noqa: E402

BOOM = "modern_cinematic_impact_boom_003"
METAL_BOOM = "Cinematic Metallic Hit, Boom, Trailer, Sub_JF_Haunted Metal Vol 1_02"
METAL_BOOM2 = "Cinematic Metallic Hit, Boom, Trailer, Sub_JF_Haunted Metal Vol 1_60"
EXPLOSION = "Olivier Girardot - Guns & Explosions/Explosion 8"
WARPED = "Explosion Warped"
BLAST = "explosion-whooshe-020"
THUNDER = "ThunderPowerful"
CRACKLE = "Strong blast with medium crackles"
TONAL_REVERSE = "Async Tonal Deep"
RISER = "Disturbing Risers 06"
RISE = "Bluezone-BC0224-rise-001"
ROCKS_SKY = "Rocks Falling from the Sky"
FLYBY_DOWN = "AbstractSpaceship_Flyby_Descending"
FLYBY = "Sci-Fi_FlyBy_18"
FLYBY_BIG = "SPACESHIP Fly By Big Long Rumble 01"
GLASS = "Shattered Glass Impact 10 A"
COLLAPSE = "building_collapse_debris_falling_rock_008"
FW_BURST = "FIREWORKS_DR05_01"
FW_CRACKLE = "Fireworks_Multi_Close_01-04-Crackle"
WHOOSH = "Whoosh"

ENDING = {
    "ending_bang": {
        "group": "ult", "len": 7.0, "variants": 1, "prenorm": True, "comp": None, "room": .55, "wet": .16, "tail": 1.6, "lufs": -10.0,
        "layers": [
            {"src": BOOM, "gain": 0},
            {"src": METAL_BOOM, "pitch": -5, "gain": -3},
            {"src": EXPLOSION, "gain": -4, "delay": .04},
            {"src": THUNDER, "off": 1.0, "len": 6.0, "gain": -7, "delay": .35, "lp": 3200, "fade_in": .3},
            {"src": CRACKLE, "off": 1.5, "len": 5.0, "gain": -13, "delay": .7, "fade_in": .2},
        ],
    },
    "ending_crunch": {
        # Everything falls back: explosions and thunder played backwards, accelerating into the point.
        "group": "ult", "len": 6.2, "variants": 1, "prenorm": True, "comp": None, "tail": .02, "lufs": -12.0,
        "layers": [
            {"src": WARPED, "reverse": True, "len": 6.2, "gain": -1, "fade_in": .8},
            {"src": THUNDER, "reverse": True, "off": .5, "len": 6.2, "gain": -6, "lp": 2600, "fade_in": 1.2},
            {"src": TONAL_REVERSE, "len": 6.2, "gain": -5, "fade_in": .6},
            {"src": RISER, "gain": -9, "delay": .4, "fade_in": .5},
        ],
    },
    "ending_bang2": {
        "group": "ult", "len": 8.0, "variants": 1, "prenorm": True, "comp": None, "room": .7, "wet": .2, "tail": 2.0, "lufs": -9.0,
        "layers": [
            {"src": BOOM, "gain": 0, "pitch": -2},
            {"src": METAL_BOOM2, "gain": -2},
            {"src": BLAST, "gain": -3, "delay": .03},
            {"src": EXPLOSION, "gain": -6, "delay": .1, "pitch": -3},
            {"src": THUNDER, "off": 1.0, "len": 7.0, "gain": -6, "delay": .4, "lp": 3000, "fade_in": .3},
            {"src": CRACKLE, "off": 1.0, "len": 6.0, "gain": -11, "delay": .9, "fade_in": .2},
        ],
    },
    "ending_whoosh": {
        # The camera dives through a scale.
        "group": "flow", "len": 2.4, "variants": 3, "comp": -18, "tail": .6, "lufs": -17.0,
        "layers": [{"src": FLYBY_DOWN, "len": 2.4, "gain": 0, "fade_in": .3}],
        "swap": {"0": [{"src": FLYBY_DOWN}, {"src": FLYBY, "off": 2.0}, {"src": FLYBY_BIG, "off": 3.0}]},
    },
    "ending_shatter": {
        # A colossus breaks apart again.
        "group": "boss", "len": 2.6, "variants": 3, "comp": -16, "room": .4, "wet": .12, "tail": .9, "lufs": -14.0,
        "layers": [
            {"src": BOOM, "pitch": 3, "gain": -2},
            {"src": GLASS, "gain": -4},
            {"src": COLLAPSE, "len": 2.4, "gain": -10, "delay": .08},
        ],
        "pitches": [0, -2, 2],
    },
    "ending_meteor": {
        # The first meteor falls on the city: it grows from a whistle to a roar, and is cut dead.
        "group": "boss", "len": 4.6, "variants": 1, "prenorm": True, "comp": None, "tail": .01, "lufs": -12.0,
        "layers": [
            {"src": ROCKS_SKY, "len": 4.6, "gain": -2, "fade_in": .8},
            {"src": RISE, "off": 9.0, "len": 4.6, "gain": -8, "fade_in": 1.5},
            {"src": FLYBY_DOWN, "pitch": -7, "len": 4.6, "gain": -6, "delay": .6, "fade_in": .6},
        ],
    },
    "ending_firework_up": {
        "group": "reward", "len": .9, "variants": 4, "comp": -18, "tail": .25, "lufs": -21.0,
        "layers": [{"src": WHOOSH, "len": .9, "gain": 0}],
        "swap": {"0": [{"slice": 3}, {"slice": 9}, {"slice": 17}, {"slice": 26}]},
        "pitches": [3, 5, 2, 6],
    },
    "ending_firework": {
        "group": "reward", "len": 2.0, "variants": 4, "comp": -18, "room": .5, "wet": .2, "tail": .8, "lufs": -18.0,
        "layers": [
            {"src": FW_BURST, "len": 2.0, "gain": 0},
            {"src": FW_CRACKLE, "len": 1.6, "gain": -6, "delay": .15},
        ],
        "swap": {"0": [{"off": 0.0}, {"off": 1.0}, {"off": 2.0}, {"off": .5}]},
        "pitches": [0, -1, 1, -2],
    },
}


def main():
    out = D.OUT
    counts_path = os.path.join(out, "sfx_manifest.json")
    counts = json.load(open(counts_path, encoding="utf-8"))
    for key, spec in ENDING.items():
        n = spec.get("variants", 3)
        for v in range(n):
            sf.write(os.path.join(out, f"{key}_{v}.ogg"), D.render(spec, v), D.SR, format="OGG", subtype="VORBIS")
        counts[key] = n
        print("ENDING_SFX", key, n)
    json.dump(counts, open(counts_path, "w"), indent=1, sort_keys=True)


if __name__ == "__main__":
    main()
