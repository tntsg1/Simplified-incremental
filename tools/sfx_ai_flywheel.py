"""Turn the AI takes for the hand-pulled flywheel (docs/SFX_AI_PROMPTS_LEVER.md, group 7) into game files.

Each take is filed in G:/audio_library/ai_sfx under its key, cut to where the sound does its work and
written to assets/audio/sfx. fly_catch has not been generated yet; job_done keeps the lever's thunk.

Usage: python tools/sfx_ai_flywheel.py
"""
import json
import os
import re
import shutil
import subprocess

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
UPLOADS = "C:/Users/tntsg/.claude/uploads/07eb78f8-2ac6-49ce-bd1a-46c4346f90e8"
LIBRARY = "G:/audio_library/ai_sfx"
OUT = os.path.join(ROOT, "assets", "audio", "sfx")
# The take rasps for 2.5 s: three stretches of it, each opening on a surge of the rope.
PULL = "e29685e6"
PULLS = [.34, 1.02, 1.72]
PULL_LONG = .62
# The take's first stroke is a quiet tail; the real one lands at 2.78 s.
COUGH = "423dfedf"
COUGH_AT = 2.77
COUGH_LONG = .5
# The whir is 30 dB under the knock that ends it: it is brought up to meet it, and shortened to the
# 0.35 s the rope takes to wind back.
RETURN = "9c345a58"
RETURN_KNOCK = 2.73
RETURN_WHIR = .35
RETURN_LIFT = 20.0
SPIN = "f8fbcf3d"
LOOP = 8.0
FADE = .6
SPIN_MEAN = -20.9  # the gear loop's mean volume: this runs at the same level, in its place


def run(*args):
    done = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *args], capture_output=True, text=True, encoding="utf-8", errors="replace")
    if done.returncode:
        raise SystemExit(done.stderr[-500:])


def volumes(path):
    out = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "volumedetect", "-f", "null", "-"],
                         capture_output=True, text=True, encoding="utf-8", errors="replace").stderr
    return float(re.search(r"mean_volume: (-?[\d.]+) dB", out).group(1)), float(re.search(r"max_volume: (-?[\d.]+) dB", out).group(1))


def stored(upload, key):
    # Filed under its key, once, so the uploads folder is not needed again.
    path = os.path.join(LIBRARY, "%s__%s.mp3" % (key, upload))
    if not os.path.exists(path):
        name = next(n for n in os.listdir(UPLOADS) if n.startswith(upload))
        shutil.copy2(os.path.join(UPLOADS, name), path)
    return path


def write(raw, key, index, gain):
    run("-i", raw, "-af", "volume=%.2fdB,alimiter=limit=0.95" % gain, "-c:a", "libvorbis", "-q:a", "6", os.path.join(OUT, "%s_%d.ogg" % (key, index)))
    print("%s_%d gain %.1f dB" % (key, index, gain))


def main():
    temp = os.path.join(ROOT, "build", "lever", "fly_raw.wav")
    os.makedirs(os.path.dirname(temp), exist_ok=True)
    for index, start in enumerate(PULLS):
        run("-i", stored(PULL, "cord_pull"), "-af", "aresample=44100,atrim=%.3f:%.3f,asetpts=N/SR/TB,afade=t=in:d=0.012,afade=t=out:st=%.3f:d=0.25"
            % (start, start + PULL_LONG, PULL_LONG - .25), "-ac", "2", temp)
        write(temp, "cord_pull", index, -4.0 - volumes(temp)[1])
    run("-i", stored(COUGH, "fly_cough"), "-af", "aresample=44100,atrim=%.3f:%.3f,asetpts=N/SR/TB,afade=t=out:st=%.3f:d=0.2"
        % (COUGH_AT, COUGH_AT + COUGH_LONG, COUGH_LONG - .2), "-ac", "2", temp)
    write(temp, "fly_cough", 0, -3.0 - volumes(temp)[1])
    run("-i", stored(RETURN, "cord_return"), "-filter_complex",
        "[0:a]aresample=44100,aformat=channel_layouts=stereo,asplit=2[a][b];"
        "[a]atrim=%.3f:%.3f,asetpts=N/SR/TB,volume=%.1fdB,afade=t=in:d=0.04[whir];"
        "[b]atrim=%.3f:%.3f,asetpts=N/SR/TB[knock];[whir][knock]concat=n=2:v=0:a=1[m]"
        % (RETURN_KNOCK - RETURN_WHIR, RETURN_KNOCK, RETURN_LIFT, RETURN_KNOCK, RETURN_KNOCK + .26), "-map", "[m]", temp)
    write(temp, "cord_return", 0, -6.0 - volumes(temp)[1])
    # The steady middle of the take, with its own head faded in under the tail, so the loop has no seam.
    run("-i", stored(SPIN, "fly_spin"), "-filter_complex",
        "[0:a]aresample=44100,aformat=channel_layouts=stereo,asplit=2[a][b];"
        "[a]atrim=%.3f:%.3f,asetpts=N/SR/TB,afade=t=out:st=%.3f:d=%.3f[body];"
        "[b]atrim=0:%.3f,asetpts=N/SR/TB,afade=t=in:d=%.3f,adelay=%d|%d[head];"
        "[body][head]amix=inputs=2:normalize=0:duration=first[m]"
        % (FADE, LOOP + FADE, LOOP - FADE, FADE, FADE, FADE, int((LOOP - FADE) * 1000), int((LOOP - FADE) * 1000)),
        "-map", "[m]", temp)
    write(temp, "fly_spin", 0, SPIN_MEAN - volumes(temp)[0])
    manifest_path = os.path.join(OUT, "sfx_manifest.json")
    manifest = json.load(open(manifest_path, encoding="utf-8"))
    manifest.update({"cord_pull": len(PULLS), "fly_cough": 1, "cord_return": 1, "fly_spin": 1})
    json.dump(manifest, open(manifest_path, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1, sort_keys=True)
    os.remove(temp)


main()
