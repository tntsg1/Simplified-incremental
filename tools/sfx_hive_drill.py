"""The hive and the drill in Core Siege, heard: cut from recordings in the Sonniss pool.

hive_buzz: a fly, slowed and stacked three deep into a swarm. hive_launch: a small rocket leaving its cell.
hive_pop: a firework's crackle where a bee lands, three takes. drill_spin: an electric drill revving up.
drill_hit: steel hit with the bit still turning. drill_boom: the end of the run going through.
phantom_zap: a blaster, short and high, for the phase turrets. rewind_ticks: a clock run backwards and fast.
rewind_snap: a blast pulled in backwards, then struck. prism_charge: a power-up, run fast, as light gathers.
prism_beam: a beam held while the fan sweeps.

Usage: python tools/sfx_hive_drill.py
"""
import json
import os
import re
import subprocess

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
POOL = "G:/audio_library/sonniss/files"
OUT = os.path.join(ROOT, "assets", "audio", "sfx")
FLY = "Insect, Fly - 31 - buzzing around, pass by, landing.wav"
ROCKET = "Steampunk Weapons - Rocket Launcher - Shot - 04.wav"
CRACKLE = "FRWKComr_InsJ_Fireworks_Multi_Close_01-04-Crackle.wav"
DRILL = "TOOLPowr_Drill Burst, Rev, Mechanical Tool, Electric,_Jake Fielding_Drill_09.wav"
BULKHEAD = "sci-fi metal impact, steel bulkhead hit, low 01.wav"
BLAST = "Bluezone_BC0288_combat_drone_weapon_explosion_004.wav"
ANVIL = "Bluezone_BC0258_cinematic_metal_anvil_impact_005.wav"
BLASTER = "Blast Laser 4.wav"
CLOCK = "Clock 070.wav"
POWER = "Short_PowerUp_005.wav"
BEAM = "Laser_Beam_004.wav"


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
    # A negative pitch plays the cut backwards.
    seconds = (end - start) / abs(pitch)
    back = "areverse," if pitch < 0 else ""
    return ("[%s]aresample=44100,aformat=channel_layouts=stereo,atrim=%.3f:%.3f,asetpts=N/SR/TB,%sasetrate=%d,aresample=44100,"
            "afade=t=in:d=0.004,afade=t=out:st=%.3f:d=%.3f[%s]" % (label_in, start, end, back, int(44100 * abs(pitch)), seconds - fade, fade, label_out))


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
    temp = os.path.join(ROOT, "build", "lever", "hive_raw.wav")
    os.makedirs(os.path.dirname(temp), exist_ok=True)
    layered(temp, (FLY, 8.3, 9.5, .55, .4, 0.0, 0), (FLY, 8.5, 9.7, .48, .4, -2.0, 70), (FLY, 2.4, 3.6, .66, .4, 2.0, 140))
    write(temp, "hive_buzz", 0, -4.0)
    layered(temp, (ROCKET, 0.0, .9, 1.6, .3, 0.0, 0))
    write(temp, "hive_launch", 0, -4.0)
    takes = [1.82, 2.04, 2.62]
    for index, start in enumerate(takes):
        layered(temp, (CRACKLE, start, start + .3, .9, .15, 0.0, 0))
        write(temp, "hive_pop", index, -5.0)
    layered(temp, (DRILL, .12, 1.35, 1.0, .25, 0.0, 0), (DRILL, .2, 1.35, 1.45, .3, -7.0, 120))
    write(temp, "drill_spin", 0, -3.0)
    layered(temp, (BULKHEAD, .07, .7, 1.25, .3, 0.0, 0), (DRILL, .3, .55, 1.7, .1, -5.0, 0))
    write(temp, "drill_hit", 0, -3.0)
    layered(temp, (BLAST, 0.0, 2.6, .85, 1.0, 0.0, 0), (ANVIL, 0.0, 1.2, .7, .6, -6.0, 0))
    write(temp, "drill_boom", 0, -1.0)
    layered(temp, (BLASTER, .1, 1.0, 1.35, .3, 0.0, 0))
    write(temp, "phantom_zap", 0, -5.0)
    layered(temp, (CLOCK, 0.0, 4.95, -3.6, .15, 0.0, 0))
    write(temp, "rewind_ticks", 0, -4.0)
    layered(temp, (BLAST, 0.0, 1.6, -1.0, .02, 0.0, 0), (ANVIL, 0.0, 1.4, .8, .7, -2.0, 1560))
    write(temp, "rewind_snap", 0, -1.0)
    layered(temp, (POWER, .2, 1.95, 2.4, .08, 0.0, 0))
    write(temp, "prism_charge", 0, -4.0)
    layered(temp, (BEAM, 0.0, 1.3, .85, .45, 0.0, 0), (BEAM, 0.0, 1.0, .6, .4, -6.0, 0))
    write(temp, "prism_beam", 0, -2.0)
    manifest_path = os.path.join(OUT, "sfx_manifest.json")
    manifest = json.load(open(manifest_path, encoding="utf-8"))
    manifest.update({"hive_buzz": 1, "hive_launch": 1, "hive_pop": len(takes), "drill_spin": 1, "drill_hit": 1, "drill_boom": 1, "phantom_zap": 1, "rewind_ticks": 1, "rewind_snap": 1, "prism_charge": 1, "prism_beam": 1})
    json.dump(manifest, open(manifest_path, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1, sort_keys=True)
    os.remove(temp)


main()
