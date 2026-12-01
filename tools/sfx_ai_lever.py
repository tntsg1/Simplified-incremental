"""Turn the AI-generated lever sounds (docs/SFX_AI_PROMPTS_LEVER.md) into game files: each take is
copied from Downloads to G:/audio_library/ai_sfx under its proper name, trimmed to the transient,
levelled and written to assets/audio/sfx. Sounds not yet generated keep their recorded versions.

Usage: python tools/sfx_ai_lever.py
"""
import json
import os
import re
import shutil
import subprocess

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
DOWNLOADS = "C:/Users/tntsg/Downloads"
LIBRARY = "G:/audio_library/ai_sfx"
OUT = os.path.join(ROOT, "assets", "audio", "sfx")
# key: [(take in Downloads, seconds, pitch)], peak dB
TAKES = {
    # The fourth take hits again at 1.2 s; only the first hit is the pop.
    "lever_pop": ([("lever_pop_4.mp3", 1.3, 1.0), ("lever_pop_1.mp3", 2.0, 1.0), ("lever_pop_b3.mp3", 1.9, 1.0), ("lever_pop_b4.mp3", 1.25, 1.0)], -3.0),
    "lever_notch": ([("lever_notch_b2.mp3", .5, 1.0), ("lever_notch_b3.mp3", .55, 1.0), ("lever_notch_b4.mp3", .5, 1.0)], -3.0),
    "lever_slip": ([("lever_slip .mp3", 1.3, 1.0)], -3.0),
    "lever_thunk": ([("lever_thunk .mp3", 1.6, 1.0)], -1.0),
    "lever_slam": ([("lever_slam .mp3", 4.0, 1.0)], -3.0),
    # The take has a second tick at 0.19 s; only the first is the switch.
    "code_key": ([("code_key .mp3", .16, 1.0), ("code_key .mp3", .16, 1.07), ("code_key .mp3", .16, 1.14)], -1.0),
}
DROPLET = "ult_droplet.mp3"
DROPLET_PEAK = -2.0  # as loud as the charge it replaced
DROPLET_FIRE = 1.15  # when the droplet flies: the climb's peak has to land here
DROPLET_TOP = .55  # where that peak falls in the take
GEAR = "gear_loop.mp3"
# The engine in the core is a real one from the Sonniss pool: a cement works over a museum gas engine.
ENGINE = ["CEFA - Engine and Rock Rattle Hard 02.wav", "Coolspring_Power_Museum_Gas_Engine_slide_click_metal_machine_gear_gears_crank_rhythmic_clack_grind_motion.wav"]
POOL = "G:/audio_library/sonniss/files"
ENGINE_LOOP = 4.0
LOOP = 8.0
FADE = .6


def run(*args):
    done = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *args], capture_output=True, text=True, encoding="utf-8", errors="replace")
    if done.returncode:
        raise SystemExit(done.stderr[-500:])


def peak(path):
    out = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "volumedetect", "-f", "null", "-"],
                         capture_output=True, text=True, encoding="utf-8", errors="replace")
    return float(re.search(r"max_volume: (-?[\d.]+) dB", out.stderr).group(1))


def stored(take, key):
    # Keep the original under its proper name in the library; Downloads is left as it is.
    path = os.path.join(LIBRARY, "%s__%s" % (key, re.sub(r"\s+", "_", take)))
    if not os.path.exists(path):
        shutil.copy2(os.path.join(DOWNLOADS, take), path)
    return path


def main():
    os.makedirs(LIBRARY, exist_ok=True)
    temp = os.path.join(ROOT, "build", "lever", "ai_raw.wav")
    manifest_path = os.path.join(OUT, "sfx_manifest.json")
    manifest = json.load(open(manifest_path, encoding="utf-8"))
    for key, (takes, target) in TAKES.items():
        for i, (take, seconds, pitch) in enumerate(takes):
            fade = seconds * .3
            shape = ("silenceremove=start_periods=1:start_threshold=-50dB,atrim=0:%.3f,asetpts=N/SR/TB,asetrate=44100*%.3f,aresample=44100,"
                     "afade=t=out:st=%.3f:d=%.3f" % (seconds, pitch, (seconds - fade) / pitch, fade / pitch))
            run("-i", stored(take, key), "-af", shape, "-ar", "44100", "-ac", "2", temp)
            run("-i", temp, "-af", "volume=%.2fdB,alimiter=limit=0.97" % (target - peak(temp)), "-c:a", "libvorbis", "-q:a", "6", os.path.join(OUT, "%s_%d.ogg" % (key, i)))
        manifest[key] = len(takes)
        print(key, len(takes))
    # The droplet's charge: the take's quiet head goes, and silence before it puts the peak on the shot.
    run("-i", stored(DROPLET, "ult_droplet"), "-af", "atrim=0.1:1.0,asetpts=N/SR/TB,adelay=%d|%d,afade=t=out:st=%.3f:d=0.1"
        % (int((DROPLET_FIRE - DROPLET_TOP + .1) * 1000), int((DROPLET_FIRE - DROPLET_TOP + .1) * 1000), DROPLET_FIRE - DROPLET_TOP + .1 + .8), "-ar", "44100", "-ac", "2", temp)
    run("-i", temp, "-af", "volume=%.2fdB,alimiter=limit=0.95" % (DROPLET_PEAK - peak(temp)), "-c:a", "libvorbis", "-q:a", "6", os.path.join(OUT, "ult_droplet_0.ogg"))
    print("ult_droplet 1")
    # The bed from FADE on, with its own head faded in under the tail, so the loop has no seam.
    run("-i", stored(GEAR, "gear_loop"), "-filter_complex",
        "[0:a]aformat=sample_rates=44100:channel_layouts=stereo,asplit=2[a][b];"
        "[a]atrim=%.3f:%.3f,asetpts=N/SR/TB,afade=t=out:st=%.3f:d=%.3f[body];"
        "[b]atrim=0:%.3f,asetpts=N/SR/TB,afade=t=in:d=%.3f,adelay=%d|%d[head];"
        "[body][head]amix=inputs=2:normalize=0:duration=first[m]"
        % (FADE, LOOP + FADE, LOOP - FADE, FADE, FADE, FADE, int((LOOP - FADE) * 1000), int((LOOP - FADE) * 1000)),
        "-map", "[m]", temp)
    run("-i", temp, "-af", "volume=%.2fdB" % (-6.0 - peak(temp)), "-c:a", "libvorbis", "-q:a", "6", os.path.join(OUT, "gear_loop_0.ogg"))
    manifest["gear_loop"] = 1
    paths = [next(os.path.join(d, n) for d, _, fs in os.walk(POOL) for n in fs if n == name) for name in ENGINE]
    run("-i", paths[0], "-i", paths[1], "-filter_complex",
        "[0:a]aformat=sample_rates=44100:channel_layouts=stereo,atrim=1:6,asetpts=N/SR/TB,asetrate=44100*0.8,aresample=44100,lowpass=f=2600[a];"
        "[1:a]aformat=sample_rates=44100:channel_layouts=stereo,atrim=0.5:5.1,asetpts=N/SR/TB,asetrate=44100*0.7,aresample=44100,volume=-5dB[b];"
        "[a][b]amix=inputs=2:normalize=0:duration=shortest[m]", "-map", "[m]", temp)
    wide = temp + ".wide.wav"
    os.replace(temp, wide)
    run("-i", wide, "-filter_complex",
        "[0:a]asplit=2[a][b];"
        "[a]atrim=%.3f:%.3f,asetpts=N/SR/TB,afade=t=out:st=%.3f:d=%.3f[body];"
        "[b]atrim=0:%.3f,asetpts=N/SR/TB,afade=t=in:d=%.3f,adelay=%d|%d[head];"
        "[body][head]amix=inputs=2:normalize=0:duration=first,alimiter=limit=0.97[m]"
        % (FADE, ENGINE_LOOP + FADE, ENGINE_LOOP - FADE, FADE, FADE, FADE, int((ENGINE_LOOP - FADE) * 1000), int((ENGINE_LOOP - FADE) * 1000)),
        "-map", "[m]", temp)
    os.remove(wide)
    run("-i", temp, "-af", "volume=%.2fdB" % (-3.0 - peak(temp)), "-c:a", "libvorbis", "-q:a", "6", os.path.join(OUT, "engine_loop_0.ogg"))
    manifest["engine_loop"] = 1
    json.dump(manifest, open(manifest_path, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1, sort_keys=True)
    os.remove(temp)
    print("gear_loop 1")


main()
