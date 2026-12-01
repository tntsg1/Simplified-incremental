"""Build the overload lever's hardware from real recordings in the local Sonniss pool: every sound is
a layered stack of cast iron, gears and heavy metal, levelled, and written to assets/audio/sfx.

Usage: python tools/sfx_mechanism.py
A preview of the whole haul goes to build/lever/lever_sequence.mp3.
"""
import json
import os
import re
import subprocess

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
POOL = "G:/audio_library/sonniss/files"
OUT = os.path.join(ROOT, "assets", "audio", "sfx")
TEMP = os.path.join(ROOT, "build", "lever", "mix")
FILES = {}
for folder, _, names in os.walk(POOL):
    if "__MACOSX" not in folder:
        for name in names:
            FILES[name] = os.path.join(folder, name)


def source(part):
    hits = [path for name, path in FILES.items() if part in name]
    if not hits:
        raise SystemExit("no recording matches " + part)
    return hits[0]


COG = "outer_cogwheel_single_hammer_impacts"
COGS = "outer_cogwheel_multiple_hammer_impacts"
GEARS = "tiny_gears_small_mechanism_click_complex_011"
GEAR_CLICK = "tiny_gears_small_mechanism_click_003"
STEAM = "steampunk_machine_mechanical_texture_heavy_impact_011"
LATCH = "MECHLtch_Click Deep Mechanism Latch"
BOLT = "Metal_Barrel_Bolt_Lock_Loose_Handling_03"
ENGINE = "Coolspring_Power_Museum_Gas_Engine_slide_click"
TURRET = "WR_INT_Turret Movements_Short_Troop Area POV_Mono"
TANK = "heavy_metal_impact_large_tank_01_03"
BARREL = "heavy_metal_impact_steel_barrel_01"
PLATE = "heavy_metal_impact_metal_plate_medium"
BULKHEAD = "sci-fi metal impact, steel bulkhead hit, low 01"
SLAM = "IMPACT METAL Short Slam_03"
HAMMER = "HORROR - Hammer Impact, huge"
PIPE = "metal_pipe_hit_2"
FILE_TAP = "METLImpt_Metal Old File Impact Tap"
SPACE = "R300_Keyboard_Space-Bar_07"
ANVIL = "cinematic_metal_anvil_impact_005"

# layer: (recording, start s, length s, pitch, gain dB, delay s)
# key: [variants of [layers]], peak dB
RECIPES = {
    "lever_notch": ([
        [(COG, 0, .3, .72, 0, 0), (STEAM, 0, .5, .8, -4, 0), (GEARS, 0, .2, .6, -5, .03), (PLATE, 0, .5, .62, -12, 0)],
        [(COG, 0, .3, .8, 0, 0), (STEAM, 0, .5, .72, -4, 0), (GEARS, 0, .2, .7, -5, .02), (PLATE, 0, .5, .7, -12, 0)],
        [(COGS, 0, .35, .75, 0, 0), (STEAM, 0, .5, .86, -5, 0), (GEARS, 0, .2, .54, -5, .04), (PLATE, 0, .5, .56, -12, 0)],
    ], -3.0),
    "lever_pop": ([
        [(BOLT, 0, 1.0, .75, 0, 0), (COGS, 0, .6, .6, -3, .05), (LATCH, 0, .38, .7, -3, .02), (BARREL, 0, 1.0, .7, -14, 0)],
    ], -4.0),
    "lever_slip": ([
        [(GEARS, 0, .2, .46, 0, 0), (GEARS, 0, .2, .5, -1, .1), (GEARS, 0, .2, .55, -2, .2), (GEARS, 0, .2, .6, -4, .3), (BOLT, 0, .8, .8, -6, .1)],
    ], -6.0),
    "lever_thunk": ([
        [(LATCH, 0, .38, .62, 0, 0), (SLAM, 0, 1.6, .85, -1, 0), (TANK, 0, 2.6, .78, -3, .01), (BULKHEAD, 0, 2.4, .9, -6, 0), (COGS, 0, .6, .55, -6, .05)],
    ], -1.0),
    "lever_slam": ([
        [(HAMMER, 0, 3.0, .8, 0, 0), (TANK, 0, 2.4, .62, -5, .02)],
    ], -3.0),
    "code_key": ([
        [(FILE_TAP, 0, .4, .9, 0, 0), (COG, 0, .25, 1.1, -5, 0), (SPACE, 0, .25, .8, -6, 0)],
        [(FILE_TAP, 0, .4, 1.0, 0, 0), (COG, 0, .25, 1.2, -5, 0), (SPACE, 0, .25, .85, -6, 0)],
        [(FILE_TAP, 0, .4, 1.1, 0, 0), (COG, 0, .25, 1.3, -5, 0), (SPACE, 0, .25, .9, -6, 0)],
    ], -6.0),
    "core_knock": ([
        [(ANVIL, 0, 1.6, .9, 0, 0), (PIPE, 0, .4, .7, -3, 0), (BARREL, 0, 1.4, .8, -6, 0)],
        [(ANVIL, 0, 1.6, 1.0, 0, 0), (PIPE, 0, .4, .8, -3, 0), (BARREL, 0, 1.4, .9, -6, 0)],
    ], -4.0),
}
GEAR_LOOP = [(ENGINE, 1.0, 3.0, .86, 0, 0), (TURRET, 3.0, 3.0, 1.0, -4, 0)]
LOOP_LENGTH = 2.6


def run(*args):
    done = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *args], capture_output=True, text=True, encoding="utf-8", errors="replace")
    if done.returncode:
        raise SystemExit(done.stderr[-600:])


def peak(path):
    out = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "volumedetect", "-f", "null", "-"],
                         capture_output=True, text=True, encoding="utf-8", errors="replace")
    return float(re.search(r"max_volume: (-?[\d.]+) dB", out.stderr).group(1))


def layer_filter(i, layer):
    part, start, seconds, pitch, gain, delay = layer
    ms = int(delay * 1000)
    # A one-shot starts on its transient: any silence before it would lag the hand.
    lead = "silenceremove=start_periods=1:start_threshold=-48dB," if start == 0 else ""
    return ("[%d:a]aformat=sample_rates=44100:channel_layouts=stereo,%satrim=%.3f:%.3f,asetpts=N/SR/TB,"
            "asetrate=44100*%.3f,aresample=44100,afade=t=out:st=%.3f:d=%.3f,volume=%.1fdB,adelay=%d|%d[l%d]"
            % (i, lead, start, start + seconds, pitch, seconds * .6 / pitch, seconds * .4 / pitch, gain, ms, ms, i))


def mix(layers, out, target):
    inputs = []
    chain = []
    for i, layer in enumerate(layers):
        inputs += ["-i", source(layer[0])]
        chain.append(layer_filter(i, layer))
    labels = "".join("[l%d]" % i for i in range(len(layers)))
    chain.append("%samix=inputs=%d:normalize=0:duration=longest,alimiter=limit=0.97[m]" % (labels, len(layers)))
    raw = os.path.join(TEMP, "raw.wav")
    run(*inputs, "-filter_complex", ";".join(chain), "-map", "[m]", raw)
    run("-i", raw, "-af", "volume=%.2fdB" % (target - peak(raw)), "-c:a", "libvorbis", "-q:a", "6", out)


def build_loop():
    # Two passes of the same bed, crossfaded so the end runs into the start with no seam.
    wide = os.path.join(TEMP, "gear_wide.wav")
    inputs = []
    chain = []
    for i, layer in enumerate(GEAR_LOOP):
        inputs += ["-i", source(layer[0])]
        chain.append(layer_filter(i, layer))
    chain.append("[l0][l1]amix=inputs=2:normalize=0:duration=longest,alimiter=limit=0.97[m]")
    run(*inputs, "-filter_complex", ";".join(chain), "-map", "[m]", wide)
    fade = .4
    out = os.path.join(OUT, "gear_loop_0.ogg")
    joined = os.path.join(TEMP, "gear_joined.wav")
    # The bed from `fade` on, with the head of the bed faded in under its last `fade` seconds.
    run("-i", wide, "-filter_complex",
        "[0:a]asplit=2[a][b];[a]atrim=%.3f:%.3f,asetpts=N/SR/TB,afade=t=out:st=%.3f:d=%.3f[body];"
        "[b]atrim=0:%.3f,asetpts=N/SR/TB,afade=t=in:d=%.3f,adelay=%d|%d[head];"
        "[body][head]amix=inputs=2:normalize=0:duration=first[m]"
        % (fade, LOOP_LENGTH + fade, LOOP_LENGTH - fade, fade, fade, fade, int((LOOP_LENGTH - fade) * 1000), int((LOOP_LENGTH - fade) * 1000)),
        "-map", "[m]", joined)
    run("-i", joined, "-af", "volume=%.2fdB" % (-6.0 - peak(joined)), "-c:a", "libvorbis", "-q:a", "6", out)


def main():
    os.makedirs(TEMP, exist_ok=True)
    os.makedirs(os.path.join(ROOT, "build", "lever"), exist_ok=True)
    manifest_path = os.path.join(OUT, "sfx_manifest.json")
    manifest = json.load(open(manifest_path, encoding="utf-8"))
    for key, (variants, target) in RECIPES.items():
        for i, layers in enumerate(variants):
            mix(layers, os.path.join(OUT, "%s_%d.ogg" % (key, i)), target)
        manifest[key] = len(variants)
        print(key, len(variants))
    build_loop()
    manifest["gear_loop"] = 1
    manifest.pop("crank_click", None)
    for name in os.listdir(OUT):
        if name.startswith("crank_click_"):
            os.remove(os.path.join(OUT, name))
    json.dump(manifest, open(manifest_path, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1, sort_keys=True)
    # A listening sketch: pop, a haul with five notches over the gears, then the lock.
    sfx = lambda key: os.path.join(OUT, key + ".ogg")
    steps = [("lever_pop_0", 0), ("lever_notch_0", 1200), ("lever_notch_1", 1520), ("lever_notch_2", 1830), ("lever_notch_0", 2130), ("lever_thunk_0", 2520), ("lever_slam_0", 2520)]
    inputs = ["-stream_loop", "1", "-i", sfx("gear_loop_0")]
    chain = ["[0:a]atrim=0:1.4,asetpts=N/SR/TB,afade=t=in:d=0.08,afade=t=out:st=1.25:d=0.15,volume=-5dB,adelay=1100|1100[g]"]
    labels = "[g]"
    for i, (key, ms) in enumerate(steps):
        inputs += ["-i", sfx(key)]
        chain.append("[%d:a]adelay=%d|%d[s%d]" % (i + 1, ms, ms, i))
        labels += "[s%d]" % i
    chain.append("%samix=inputs=%d:normalize=0:duration=longest,alimiter=limit=0.97[m]" % (labels, len(steps) + 1))
    run(*inputs, "-filter_complex", ";".join(chain), "-map", "[m]", "-c:a", "libmp3lame", "-q:a", "2", os.path.join(ROOT, "build", "lever", "lever_sequence.mp3"))
    print("gear_loop built")


main()
