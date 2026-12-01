"""The bleed's gas (Fourier's launcher), cut from real steam recordings in the Sonniss pool.

bleed_pop: a plug blowing out, three short blasts. bleed_jet: steam at full bore, a seamless loop.

Usage: python tools/sfx_bleed.py
"""
import json
import os
import re
import subprocess

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
POOL = "G:/audio_library/sonniss/files"
OUT = os.path.join(ROOT, "assets", "audio", "sfx")
BLASTS = "166000 - Steam Blasts.wav"
PIPE = "Steam Blast,Tube or Pipe,Distant.wav"
POPS = [(0.0, .55), (4.72, .8), (1.22, .75)]  # start, length
LOOP = 1.9  # the steady stretch of the pipe take
FROM = .35
FADE = .35
JET_MEAN = -16.0  # as present as the engine loop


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


def main():
    temp = os.path.join(ROOT, "build", "lever", "bleed_raw.wav")
    os.makedirs(os.path.dirname(temp), exist_ok=True)
    for index, (start, long) in enumerate(POPS):
        run("-i", source(BLASTS), "-af", "aresample=44100,aformat=channel_layouts=stereo,atrim=%.3f:%.3f,asetpts=N/SR/TB,afade=t=in:d=0.006,afade=t=out:st=%.3f:d=0.25"
            % (start, start + long, long - .25), temp)
        write(temp, "bleed_pop", index, -2.0 - volumes(temp)[1])
    # The steady stretch, with its own head faded in under the tail, so the loop has no seam.
    run("-i", source(PIPE), "-filter_complex",
        "[0:a]aresample=44100,aformat=channel_layouts=stereo,asplit=2[a][b];"
        "[a]atrim=%.3f:%.3f,asetpts=N/SR/TB,afade=t=out:st=%.3f:d=%.3f[body];"
        "[b]atrim=%.3f:%.3f,asetpts=N/SR/TB,afade=t=in:d=%.3f,adelay=%d|%d[head];"
        "[body][head]amix=inputs=2:normalize=0:duration=first[m]"
        % (FROM + FADE, FROM + FADE + LOOP, LOOP - FADE, FADE, FROM, FROM + FADE, FADE, int((LOOP - FADE) * 1000), int((LOOP - FADE) * 1000)),
        "-map", "[m]", temp)
    write(temp, "bleed_jet", 0, JET_MEAN - volumes(temp)[0])
    manifest_path = os.path.join(OUT, "sfx_manifest.json")
    manifest = json.load(open(manifest_path, encoding="utf-8"))
    manifest.update({"bleed_pop": len(POPS), "bleed_jet": 1})
    json.dump(manifest, open(manifest_path, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1, sort_keys=True)
    os.remove(temp)


main()
