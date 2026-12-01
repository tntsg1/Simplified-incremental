"""The launchers' own hardware and the overdrive's fire, cut from recordings in the Sonniss pool.

panel_fly: the keycap flying out. latch_click: a hand taking hold. plug_in: the connector going home
and the arc off it. seal_tear: the foil going, three takes. sling_whip: the droplet leaving.
launch_go: breaker thrown and power surging, between a finished launcher and its ultimate.
rapid_loop: a seamless stretch of automatic fire, under the guns while they run fast.

Usage: python tools/sfx_launch.py
"""
import json
import os
import re
import subprocess

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
POOL = "G:/audio_library/sonniss/files"
OUT = os.path.join(ROOT, "assets", "audio", "sfx")
BREAKER = "Switch,ElectricalPanelBreaker,On.wav"
SURGE = "ELECArc_ArcPowerUpDesign04_InMotionAudio_Arc.wav"
ARC = "Bluezone_BC0299_electricity_surge_discharge_electrical_arc_crackling_002_01.wav"
LATCH = "MECHLtch_Click Deep Mechanism Latch Button Nearfield Thunk 02_ESM_HDLM.wav"
PAPER = "Cardboard Tearing 01 Continious.wav"
TEARS = [1.25, 1.86, 3.05]
TEAR_LONG = .24
WHOOSH = "Whoosh_Fast_02.wav"
SWISH = "Fast Action Swish_HW 05.wav"
GUN = "gun_submachine_auto_shot_00_automatic_preview_01.wav"
GUN_FROM = .145  # between two shots, seven steady rounds before the take dies away
GUN_LONG = .357
RAPID_MEAN = -18.0


def run(*args):
    done = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *args], capture_output=True, text=True, encoding="utf-8", errors="replace")
    if done.returncode:
        raise SystemExit(done.stderr[-500:])


def volumes(path):
    out = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "volumedetect", "-f", "null", "-"],
                         capture_output=True, text=True, encoding="utf-8", errors="replace").stderr
    return float(re.search(r"mean_volume: (-?[\d.]+) dB", out).group(1)), float(re.search(r"max_volume: (-?[\d.]+) dB", out).group(1))


def source(name):
    return next(os.path.join(d, name) for d, _, files in os.walk(POOL) if name in files)


def write(raw, key, index, gain):
    run("-i", raw, "-af", "volume=%.2fdB,alimiter=limit=0.95" % gain, "-c:a", "libvorbis", "-q:a", "6", os.path.join(OUT, "%s_%d.ogg" % (key, index)))
    print("%s_%d gain %.1f dB" % (key, index, gain))


def cut(name, start, long, fade, temp):
    run("-i", source(name), "-af", "aresample=44100,aformat=channel_layouts=stereo,atrim=%.3f:%.3f,asetpts=N/SR/TB,afade=t=in:d=0.004,afade=t=out:st=%.3f:d=%.3f"
        % (start, start + long, long - fade, fade), temp)


def layered(first, first_cut, second, second_cut, temp):
    # The sharp hit first, what it sets off under it.
    run("-i", source(first), "-i", source(second), "-filter_complex",
        "[0:a]aresample=44100,aformat=channel_layouts=stereo,atrim=%.3f:%.3f,asetpts=N/SR/TB[a];"
        "[1:a]aresample=44100,aformat=channel_layouts=stereo,atrim=%.3f:%.3f,asetpts=N/SR/TB,afade=t=out:st=%.3f:d=0.3[b];"
        "[a][b]amix=inputs=2:normalize=0:duration=longest[m]"
        % (first_cut[0], first_cut[1], second_cut[0], second_cut[1], second_cut[1] - second_cut[0] - .3), "-map", "[m]", temp)


def main():
    temp = os.path.join(ROOT, "build", "lever", "launch_raw.wav")
    os.makedirs(os.path.dirname(temp), exist_ok=True)
    cut(WHOOSH, 0.0, .6, .2, temp)
    write(temp, "panel_fly", 0, -5.0 - volumes(temp)[1])
    cut(LATCH, 0.0, .3, .1, temp)
    write(temp, "latch_click", 0, -4.0 - volumes(temp)[1])
    layered(LATCH, (0.0, .3), ARC, (2.0, 2.7), temp)
    write(temp, "plug_in", 0, -3.0 - volumes(temp)[1])
    for index, start in enumerate(TEARS):
        cut(PAPER, start, TEAR_LONG, .1, temp)
        write(temp, "seal_tear", index, -4.0 - volumes(temp)[1])
    cut(SWISH, 0.0, .7, .25, temp)
    write(temp, "sling_whip", 0, -3.0 - volumes(temp)[1])
    layered(BREAKER, (0.0, .4), SURGE, (0.0, 1.0), temp)
    write(temp, "launch_go", 0, -3.0 - volumes(temp)[1])
    cut(GUN, GUN_FROM, GUN_LONG, .004, temp)
    write(temp, "rapid_loop", 0, RAPID_MEAN - volumes(temp)[0])
    manifest_path = os.path.join(OUT, "sfx_manifest.json")
    manifest = json.load(open(manifest_path, encoding="utf-8"))
    manifest.update({"panel_fly": 1, "latch_click": 1, "plug_in": 1, "seal_tear": len(TEARS), "sling_whip": 1, "launch_go": 1, "rapid_loop": 1})
    json.dump(manifest, open(manifest_path, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1, sort_keys=True)
    os.remove(temp)


main()
