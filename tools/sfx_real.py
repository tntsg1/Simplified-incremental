"""TODO 521: sounds that were borrowed or carried synthesised layers, rebuilt from real recordings only.

Every sound is a stack of recordings from the local Sonniss pool (G:/audio_library/sonniss/files): cut to its
transient, pitched, filtered, faded, mixed and limited, then levelled to the loudness of what the game played
for it before (the borrowed pair, or the old file), so the mix around it does not move. No oscillators, no
noise generators.

  code_wrong        a wrong key on the core's code (was lever_slip + ui_deny)              docs/SFX_AI_PROMPTS_ALL.md 108
  last_blow         the colossus's last blow (was lever_thunk + lever_slam)                docs/SFX_AI_PROMPTS_ALL.md 110
  ult_droplet_boom  the droplet's pass (was synthesised noise and a kick under one take)   docs/SFX_AI_PROMPTS_ALL.md 5

Usage: python tools/sfx_real.py
The files before the change go to build/sfx_real/old (once); a listening file, each sound old then new with a
gap, goes to build/sfx_real/old_to_new.mp3 with its order in old_to_new.txt.
"""
import json
import os
import re
import shutil
import subprocess

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
POOL = "G:/audio_library/sonniss/files"
OUT = os.path.join(ROOT, "assets", "audio", "sfx")
WORK = os.path.join(ROOT, "build", "sfx_real")
OLD = os.path.join(WORK, "old")
FILES = {}
for folder, _, names in os.walk(POOL):
    if "__MACOSX" not in folder:
        for name in names:
            FILES[name] = os.path.join(folder, name)


def source(part):
    hits = sorted(path for name, path in FILES.items() if part in name)
    if not hits:
        raise SystemExit("no recording matches " + part)
    return hits[0]


LATCH = "MECHLtch_Click Deep Mechanism Latch Button Nearfield Thunk 02"   # Epic Stock Media, HD Lock And Mechanism
BOLT = "Metal_Barrel_Bolt_Lock_Loose_Handling_03"                        # Sound Spark, Metal Hits, Scrapes and Squeaks
RATTLE = "Metal_Jolt_Rattle_Scrape_52"                                   # SoundBits, Just Impacts II
COCK = "GUNMech_Heavy Mech Cock 03"                                      # David Dumais, Sci-Fi Weapons Pack 1 (mechanism)
CANNON = "tank_artillery_cannon_shot_012"                                # Bluezone, Tank - Explosion
HAMMER = "HORROR - Hammer Impact, huge"                                  # Game Audio Factory, Dark Materials
ANVIL = "cinematic_metal_anvil_impact_005"                               # Bluezone, Cinematic Metal Impacts
SLEDGE = "Metal_Sheets_Sledgehammer_Hit_02"                              # Sound Spark, Metal Hits, Scrapes and Squeaks
WHIP = "Swoosh_Rope_Whip_075"                                            # SoundBits, Just Whoosh 3
FLYBY = "bullet_flyby_fast_05"                                           # Gamemaster Audio, Bullet Impact Sounds
THUD = "Bullet rock Impact 4"                                            # Olivier Girardot, Hand Guns

# layer: (recording, start s, length s, pitch, gain dB, delay s, extra filter or "")
# key: (variants of [layers], (old sound: [(file key, gain dB, pitch)]), seconds)
RECIPES = {
    # A jammed bolt: it slams into its stop, bounces back and grinds; short, dry and unpleasant (no buzzer).
    "code_wrong": ([
        [(LATCH, 0, .34, .78, 4, 0, ""), (COCK, 0, .28, .82, -2, 0, "highpass=f=120"),
         (BOLT, 0, .4, .9, -9, .04, ""), (RATTLE, 0, .3, 1.05, -12, .07, "highpass=f=300")],
    ], [("lever_slip_0", -4.0, 1.0), ("ui_deny_0", 0.0, 1.0)], .5),
    # The last blow: a steel trigger cracks, then a cannon-deep metal impact, a low boom and a short steel ring.
    "last_blow": ([
        [(COCK, 0, .3, .9, 0, 0, "highpass=f=200"), (HAMMER, 0, 1.9, .78, 0, .07, ""),
         (CANNON, 0, 1.5, .8, -2, .07, "lowpass=f=5000"), (SLEDGE, 0, .8, .72, -5, .075, ""),
         (ANVIL, 0, 2.3, .8, -9, .08, "highpass=f=400")],
    ], [("lever_thunk_0", 4.0, .8), ("lever_slam_0", 0.0, .7)], 2.5),
    # The droplet's pass: a razor-thin whip crack, air torn short, one hard thud at the very end; dry.
    "ult_droplet_boom": ([
        [(WHIP, 0, .35, 1.25, 4, 0, "highpass=f=500"), (FLYBY, 0, .35, 1.3, 0, .03, "highpass=f=800"),
         (THUD, 0, .28, .62, -6, .27, "lowpass=f=3000")],
    ], [("ult_droplet_boom_0", 0.0, 1.0)], .5),
}


def run(*args):
    done = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *args], capture_output=True, text=True, encoding="utf-8", errors="replace")
    if done.returncode:
        raise SystemExit(done.stderr[-800:])


def loudness(path):
    # (looped six times: a half-second sound is too short for the gated measure on its own)
    out = subprocess.run(["ffmpeg", "-hide_banner", "-stream_loop", "5", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"],
                         capture_output=True, text=True, encoding="utf-8", errors="replace")
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", out.stderr)[-1])


def layer_filter(i, layer):
    part, start, seconds, pitch, gain, delay, extra = layer
    ms = int(delay * 1000)
    lead = "silenceremove=start_periods=1:start_threshold=-48dB," if start == 0 else ""
    return ("[%d:a]aformat=sample_rates=44100:channel_layouts=stereo,%satrim=%.3f:%.3f,asetpts=N/SR/TB,"
            "asetrate=44100*%.3f,aresample=44100,%safade=t=out:st=%.3f:d=%.3f,volume=%.1fdB,adelay=%d|%d[l%d]"
            % (i, lead, start, start + seconds, pitch, (extra + ",") if extra else "", seconds * .6 / pitch, seconds * .4 / pitch, gain, ms, ms, i))


def render_old(parts, out):
    # What the game played before: the borrowed files at their in-game gain and pitch, together.
    inputs, chain = [], []
    for i, (key, gain, pitch) in enumerate(parts):
        inputs += ["-i", os.path.join(OLD, key + ".ogg")]
        chain.append("[%d:a]aformat=sample_rates=44100:channel_layouts=stereo,asetrate=44100*%.3f,aresample=44100,volume=%.1fdB[o%d]" % (i, pitch, gain, i))
    labels = "".join("[o%d]" % i for i in range(len(parts)))
    chain.append("%samix=inputs=%d:normalize=0:duration=longest[m]" % (labels, len(parts)))
    run(*inputs, "-filter_complex", ";".join(chain), "-map", "[m]", out)


def mix(layers, seconds, out, target_lufs):
    inputs, chain = [], []
    for i, layer in enumerate(layers):
        inputs += ["-i", source(layer[0])]
        chain.append(layer_filter(i, layer))
    labels = "".join("[l%d]" % i for i in range(len(layers)))
    chain.append("%samix=inputs=%d:normalize=0:duration=longest,acompressor=threshold=-10dB:ratio=2:attack=2:release=80,"
                 "atrim=0:%.3f,afade=t=out:st=%.3f:d=%.3f,alimiter=limit=0.97[m]" % (labels, len(layers), seconds, seconds * .82, seconds * .18))
    raw = os.path.join(WORK, "raw.wav")
    run(*inputs, "-filter_complex", ";".join(chain), "-map", "[m]", raw)
    run("-i", raw, "-af", "volume=%.2fdB,alimiter=limit=0.97" % (target_lufs - loudness(raw)), "-c:a", "libvorbis", "-q:a", "6", out)


def main():
    os.makedirs(OLD, exist_ok=True)
    manifest_path = os.path.join(OUT, "sfx_manifest.json")
    manifest = json.load(open(manifest_path, encoding="utf-8"))
    order = []
    for key, (variants, old_parts, seconds) in RECIPES.items():
        for name, _, _ in old_parts:
            kept = os.path.join(OLD, name + ".ogg")
            if not os.path.exists(kept):
                shutil.copy2(os.path.join(OUT, name + ".ogg"), kept)
        old_mix = os.path.join(WORK, key + "_old.wav")
        render_old(old_parts, old_mix)
        target = loudness(old_mix)
        for i, layers in enumerate(variants):
            mix(layers, seconds, os.path.join(OUT, "%s_%d.ogg" % (key, i)), target)
        manifest[key] = len(variants)
        order.append((key, old_mix, os.path.join(OUT, key + "_0.ogg"), " + ".join(n for n, _, _ in old_parts), target))
        print(key, len(variants), "levelled to %.1f LUFS" % target)
    json.dump(manifest, open(manifest_path, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1, sort_keys=True)
    # The listening file: for each sound, what played before, a second of silence, the new one; two seconds between.
    inputs, chain, labels = [], [], ""
    t = 0.5
    lines = ["试听顺序（每个音效：旧 → 1 秒空白 → 新；两组之间 2 秒空白）", ""]
    for n, (key, old, new, was, lufs) in enumerate(order):
        for j, (path, tag) in enumerate([(old, "旧"), (new, "新")]):
            idx = len(inputs) // 2
            inputs += ["-i", path]
            ms = int(t * 1000)
            chain.append("[%d:a]aformat=sample_rates=44100:channel_layouts=stereo,adelay=%d|%d[s%d]" % (idx, ms, ms, idx))
            labels += "[s%d]" % idx
            dur = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                                       capture_output=True, text=True).stdout.strip())
            lines.append("%5.1f 秒  %s  %s%s" % (t, key, tag, ("（原来播的：%s）" % was) if tag == "旧" else "（真实录音重做，%.1f LUFS）" % lufs))
            t += dur + (1.0 if j == 0 else 2.0)
    chain.append("%samix=inputs=%d:normalize=0:duration=longest,alimiter=limit=0.97[m]" % (labels, len(inputs) // 2))
    run(*inputs, "-filter_complex", ";".join(chain), "-map", "[m]", "-c:a", "libmp3lame", "-q:a", "2", os.path.join(WORK, "old_to_new.mp3"))
    open(os.path.join(WORK, "old_to_new.txt"), "w", encoding="utf-8").write("\n".join(lines) + "\n")
    print("listening file:", os.path.join(WORK, "old_to_new.mp3"))


main()
