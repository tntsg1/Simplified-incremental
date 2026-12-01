"""What the machines do, heard: cut from recordings in the Sonniss pool.

oil_squirt: oil driven through a small gap, three takes, thick and wet. oil_gush: the whole charge going
in. slash_rip: the guillotine's crack tearing across the field; slash_hit: what it takes. knife_snap: the
cable parting. hammer_blow: a blow on the wedge. quake_boom: the last blow going through the ground.
core_blast: the core going off.

Usage: python tools/sfx_hits.py
"""
import json
import os
import re
import subprocess

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
POOL = "G:/audio_library/sonniss/files"
OUT = os.path.join(ROOT, "assets", "audio", "sfx")
WET = "gore - flesh guts gore impact blood squirt wet - hard - 49.wav"
WET_SOFT = "gore - flesh guts gore impact blood squirt wet - medium - 104.wav"
HYDRAULIC = "Whoosh_Hydraulic bomb-01.wav"
SWORD = "SWSH_Sword Slash Impact V2 Assorted 18_DDUMAIS_NONE.wav"
TEAR = "Tear and Break_VM 12.wav"
SLASHER = "Slasher Hit  05.wav"
METAL = "SWORD Hit Metal 02.wav"
HUGE = "GAF SFX01 - HORROR - Hammer Impact, huge.wav"
ANVIL = "Bluezone_BC0258_cinematic_metal_anvil_impact_005.wav"
COG = "outer_cogwheel_single_hammer_impacts_NTG2 + C417_12.wav"
RECOIL = "Recoil Blast 2.wav"


def run(*args):
    done = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *args], capture_output=True, text=True, encoding="utf-8", errors="replace")
    if done.returncode:
        raise SystemExit(done.stderr[-500:])


def peak(path):
    out = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "volumedetect", "-f", "null", "-"],
                         capture_output=True, text=True, encoding="utf-8", errors="replace").stderr
    return float(re.search(r"max_volume: (-?[\d.]+) dB", out).group(1))


def source(name):
    return next(os.path.join(d, name) for d, _, files in os.walk(POOL) if name in files)


def chain(start, end, pitch, fade, label_in, label_out):
    seconds = (end - start) / pitch
    return ("[%s]aresample=44100,aformat=channel_layouts=stereo,atrim=%.3f:%.3f,asetpts=N/SR/TB,asetrate=%d,aresample=44100,"
            "afade=t=in:d=0.004,afade=t=out:st=%.3f:d=%.3f[%s]" % (label_in, start, end, int(44100 * pitch), seconds - fade, fade, label_out))


def layered(temp, *parts):
    # Each part: (file, start, end, pitch, fade, gain dB, delay ms).
    args = []
    graph = []
    names = []
    for i, (name, start, end, pitch, fade, gain, delay) in enumerate(parts):
        args += ["-i", source(name)]
        graph.append(chain(start, end, pitch, fade, "%d:a" % i, "c%d" % i))
        graph.append("[c%d]volume=%.1fdB,adelay=%d|%d[p%d]" % (i, gain, delay, delay, i))
        names.append("[p%d]" % i)
    graph.append("".join(names) + "amix=inputs=%d:normalize=0:duration=longest[m]" % len(parts))
    run(*args, "-filter_complex", ";".join(graph), "-map", "[m]", temp)


def write(temp, key, index, target):
    gain = target - peak(temp)
    run("-i", temp, "-af", "volume=%.2fdB,alimiter=limit=0.95" % gain, "-c:a", "libvorbis", "-q:a", "6", os.path.join(OUT, "%s_%d.ogg" % (key, index)))
    print("%s_%d gain %.1f dB" % (key, index, gain))


def main():
    temp = os.path.join(ROOT, "build", "lever", "hits_raw.wav")
    os.makedirs(os.path.dirname(temp), exist_ok=True)
    takes = [(WET, 0.0, .5, .72), (WET_SOFT, .08, .6, .72), (WET, 2.05, .5 + 2.05, .62)]
    for index, (name, start, end, pitch) in enumerate(takes):
        layered(temp, (name, start, end, pitch, .2, 0.0, 0))
        write(temp, "oil_squirt", index, -3.0)
    layered(temp, (HYDRAULIC, .25, 1.25, .8, .35, 0.0, 0), (WET, 0.0, .5, .6, .2, 4.0, 0))
    write(temp, "oil_gush", 0, -2.0)
    layered(temp, (SWORD, 0.0, .55, .8, .2, 0.0, 0), (TEAR, 2.0, 2.8, 1.0, .3, 14.0, 60))
    write(temp, "slash_rip", 0, -2.0)
    layered(temp, (SLASHER, 0.0, .6, .85, .25, 0.0, 0))
    write(temp, "slash_hit", 0, -3.0)
    layered(temp, (METAL, .05, .4, .8, .15, 0.0, 0))
    write(temp, "knife_snap", 0, -3.0)
    layered(temp, (COG, 0.0, .34, .8, .12, 0.0, 0), (HUGE, 2.15, 2.65, .8, .25, -6.0, 0))
    write(temp, "hammer_blow", 0, -2.0)
    layered(temp, (HUGE, .55, 1.25, .7, .4, 0.0, 0), (ANVIL, 0.0, 1.8, .7, .9, -8.0, 0))
    write(temp, "quake_boom", 0, -1.0)
    layered(temp, (RECOIL, 0.0, 1.3, .9, .5, 0.0, 0))
    write(temp, "core_blast", 0, -2.0)
    manifest_path = os.path.join(OUT, "sfx_manifest.json")
    manifest = json.load(open(manifest_path, encoding="utf-8"))
    manifest.update({"oil_squirt": len(takes), "oil_gush": 1, "slash_rip": 1, "slash_hit": 1, "knife_snap": 1, "hammer_blow": 1, "quake_boom": 1, "core_blast": 1})
    json.dump(manifest, open(manifest_path, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1, sort_keys=True)
    os.remove(temp)


main()
