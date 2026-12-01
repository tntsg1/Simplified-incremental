"""Record launch-trailer clips (tests/launch_clip.gd) with Movie Maker at 1920x1080, Chinese interface.

Usage: python tools/launch_clips.py <name>=<scenario>@<seconds> ...
  e.g. python tools/launch_clips.py fresh=fresh@14 peak_a=peak:6:8:1.0@4
Output: E:/godot/steam-release/SKYGUARD-5427620/launch-trailer/footage/<name>.mp4 (+ <name>.wav, the game's own sound)
"""
import os
import re
import subprocess
import sys

GODOT = "E:/godot/godot47/Godot_v4.7-stable_win64_console.exe"
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT = os.environ.get("SG_OUT", "E:/godot/steam-release/SKYGUARD-5427620/launch-trailer/footage")
FPS = int(os.environ.get("SG_FPS", "30"))
LANG = os.environ.get("SG_LANG", "zh")
os.makedirs(OUT, exist_ok=True)
OVERRIDE = os.path.join(ROOT, "override.cfg")
if not os.path.exists(OVERRIDE) and not os.environ.get("SG_KEEP_OVERRIDE"):
    with open(OVERRIDE, "w") as f:
        f.write("[display]\n\nwindow/size/window_width_override=1920\nwindow/size/window_height_override=1080\n")
    import atexit
    atexit.register(os.remove, OVERRIDE)
for spec in sys.argv[1:]:
    name, rest = spec.split("=", 1)
    scenario, seconds = rest.rsplit("@", 1)
    avi = os.path.join(OUT, name + ".avi")
    for attempt in range(2):
        run = subprocess.run([GODOT, "--path", ROOT, "--write-movie", avi, "--fixed-fps", str(FPS), "--resolution", "1920x1080",
                              "--position", "5000,5000", "--script", "res://tests/launch_clip.gd", "--", scenario, seconds, LANG],
                             capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=1500)
        m = re.search(r"CLIP_START (\d+)", run.stdout)
        if m and "CLIP_END" in run.stdout:
            start = int(m.group(1)) / float(FPS)
            mp4 = os.path.join(OUT, name + ".mp4")
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-ss", "%.3f" % start, "-i", avi, "-t", seconds, "-vf", "scale=1920:1080:flags=lanczos",
                            "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "14" if FPS > 30 else "17", "-preset", "medium", "-r", str(FPS), "-an", "-movflags", "+faststart", mp4], check=True)
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-ss", "%.3f" % start, "-i", avi, "-t", seconds, "-vn", "-c:a", "pcm_s16le", os.path.join(OUT, name + ".wav")])
            if not os.environ.get("SG_KEEP_AVI"):
                os.remove(avi)
            print("CLIP", name, "%.0f KB" % (os.path.getsize(mp4) / 1024), run.stdout.strip().splitlines()[-1][:160])
            break
        print("RETRY" if attempt == 0 else "FAILED", name, run.stdout[-400:], run.stderr[-400:])
