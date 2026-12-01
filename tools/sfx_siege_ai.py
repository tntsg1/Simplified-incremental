"""Core Siege sounds made with an AI generator from docs/SFX_AI_PROMPTS_SIEGE.md, cut for the game.

The generator gives long takes. Each is cut on its own: a hit from where it starts, a riser so it ends
just after its loudest moment, the overload burn as a seamless loop. Takes sit in G:/audio_library/ai_sfx/siege
as <key>_<n>.mp3; this writes assets/audio/sfx/<key>_<n>.ogg and registers each key's take count.

Usage: python tools/sfx_siege_ai.py
"""
import glob
import json
import os
import re
import subprocess

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
TAKES = "G:/audio_library/ai_sfx/siege"
OUT = os.path.join(ROOT, "assets", "audio", "sfx")
# key: (how it is cut, seconds kept, fade out, peak dB, lead before the loudest moment for a riser)
CUTS = {
	"card_pick": ("hit", .5, .2, -4.0, 0.0),
	"card_miss": ("hit", .45, .2, -8.0, 0.0),
	"overload_up_1": ("hit", 1.3, .5, -4.0, 0.0),
	"overload_up_2": ("rise", 1.4, .5, -3.0, .8),
	"overload_up_3": ("hit", 1.9, .8, -2.0, 0.0),
	"overload_burn": ("loop", 3.0, .4, -10.0, 0.0),
	"overload_break": ("hit", 1.0, .5, -3.0, 0.0),
	"bonus_appear": ("rise", .75, .2, -5.0, .55),
	"bonus_hit": ("hit", 1.3, .6, -2.0, 0.0),
	"bonus_miss": ("hit", .6, .3, -9.0, 0.0),
	"core_guard": ("hit", 1.0, .5, -3.0, 0.0),
	"lance_fire": ("hit", 1.7, .6, -2.0, 0.0),
	"blades_spin": ("rise", 1.4, .5, -3.0, .9),
	"orbit_launch": ("hit", 1.6, .6, -3.0, 0.0),
}
BIN = .02


def run(*args):
	done = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *args], capture_output=True, text=True, encoding="utf-8", errors="replace")
	if done.returncode:
		raise SystemExit(done.stderr[-500:])


def envelope(path):
	# RMS in dB, one value every BIN seconds.
	out = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "aresample=8000,asetnsamples=%d,astats=metadata=1:reset=1,ametadata=print:key=lavfi.astats.Overall.RMS_level" % int(8000 * BIN), "-f", "null", "-"],
						 capture_output=True, text=True, encoding="utf-8", errors="replace").stderr
	levels = []
	for value in re.findall(r"RMS_level=(-?[\d.]+|-inf)", out):
		levels.append(-120.0 if value == "-inf" else float(value))
	return levels


def peak(path):
	out = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "volumedetect", "-f", "null", "-"],
						 capture_output=True, text=True, encoding="utf-8", errors="replace").stderr
	return float(re.search(r"max_volume: (-?[\d.]+) dB", out).group(1))


def start_of(levels, mode, keep, lead):
	loudest = max(range(len(levels)), key=lambda i: levels[i])
	if mode == "rise":
		return max(0.0, loudest * BIN - lead)
	# A hit starts where it first comes within 24 dB of its loudest.
	first = next(i for i, level in enumerate(levels) if level >= levels[loudest] - 24.0)
	return max(0.0, first * BIN - .01)


def cut(source, target, mode, keep, fade, level, lead):
	temp = target + ".wav"
	if mode == "loop":
		# A steady stretch from the middle; its tail fades in over its head, so the end runs back into the start.
		levels = envelope(source)
		at = len(levels) * BIN * .3
		graph = ("[0:a]aresample=44100,aformat=channel_layouts=stereo,atrim=%.3f:%.3f,asetpts=N/SR/TB,asplit[a][b];"
				 "[a]atrim=0:%.3f,asetpts=N/SR/TB,afade=t=in:d=%.3f[body];"
				 "[b]atrim=%.3f:%.3f,asetpts=N/SR/TB,afade=t=out:d=%.3f[tail];"
				 "[body][tail]amix=inputs=2:normalize=0:duration=first[m]") % (at, at + keep + fade, keep, fade, keep, keep + fade, fade)
	else:
		start = start_of(envelope(source), mode, keep, lead)
		graph = ("[0:a]aresample=44100,aformat=channel_layouts=stereo,atrim=%.3f:%.3f,asetpts=N/SR/TB,"
				 "afade=t=in:d=0.004,afade=t=out:st=%.3f:d=%.3f[m]") % (start, start + keep, keep - fade, fade)
	run("-i", source, "-filter_complex", graph, "-map", "[m]", temp)
	gain = level - peak(temp)
	run("-i", temp, "-af", "volume=%.2fdB,alimiter=limit=0.95" % gain, "-c:a", "libvorbis", "-q:a", "6", target)
	os.remove(temp)
	print("%s gain %.1f dB" % (os.path.basename(target), gain))


def main():
	manifest_path = os.path.join(OUT, "sfx_manifest.json")
	manifest = json.load(open(manifest_path, encoding="utf-8"))
	for key, (mode, keep, fade, level, lead) in CUTS.items():
		takes = sorted(glob.glob(os.path.join(TAKES, key + "_*.mp3")))
		for n, source in enumerate(takes):
			cut(source, os.path.join(OUT, "%s_%d.ogg" % (key, n)), mode, keep, fade, level, lead)
		if takes:
			manifest[key] = len(takes)
	json.dump(manifest, open(manifest_path, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1, sort_keys=True)


main()
