"""Turn the AI takes generated from docs/SFX_AI_PROMPTS_ALL.md into game files.

Each take is filed in G:/audio_library/ai_sfx under its key, cut to where the sound does its work,
levelled to the sound it replaces and written to assets/audio/sfx. The replaced sound is kept in
G:/audio_library/old_sfx, so a take that fails in the game can be put back.

Usage: python tools/sfx_ai_batch.py
"""
import os
import re
import shutil
import subprocess

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
UPLOADS = "C:/Users/tntsg/.claude/uploads/07eb78f8-2ac6-49ce-bd1a-46c4346f90e8"
LIBRARY = "G:/audio_library/ai_sfx"
OLD = "G:/audio_library/old_sfx"
OUT = os.path.join(ROOT, "assets", "audio", "sfx")
# The D pentatonic the foil's bells have always been tuned to.
SCALE = [1.0, 1.122, 1.26, 1.498]
# key: [(upload, start, end, pitch, fade)], one entry per variant. A take may serve several variants
# at different pitches; start and end are in the take's own seconds, before the pitch change.
TAKES = {
    "w1_fire": [("80ba31c6", 0, .8, 1, .3), ("65123091", 0, .8, 1, .3), ("e111b0bc", 0, .8, 1, .3)],
    # The first 0.3 s of the take is silent; past 1.4 s it is only rumble.
    "w1_hit": [("eaf52642", .33, 1.45, 1, .4), ("eaf52642", .33, 1.45, .93, .4), ("eaf52642", .33, 1.45, 1.07, .4)],
    "w2_hit": [("fb6d3450", 0, .3, 1, .08), ("fb6d3450", 0, .3, .92, .08), ("fb6d3450", 0, .3, 1.08, .08)],
    "w3_fire": [("4a7cd1d1", 0, .9, 1, .35), ("ebbbc555", 0, .9, 1, .35), ("bc1894da", 0, .9, 1, .35)],
    # The take is nearly flat; this stretch is the part that climbs.
    "boss_windup": [("2da88fde", 1.2, 2.55, 1, .08)],
    # Only the first of the two blasts, with its own decay.
    "boss_alarm": [("afed6b87", .25, 3.75, 1, .4)],
    # The jam comes to a head at 9.5 s, right where the boom takes over.
    "ult_pi": [("c8bf74d4", 7.45, 9.5, 1, .03)],
    "ult_mandelbrot": [("7cb842d6", 0, 3.5, 1, .6)],
    # Played at half pitch by the game, so it is stored an octave up to come out at its real note.
    "prime_beat": [("e9877569", 0, 2.4, 2, .3)],
    "ult_fourier": [("7ae1c2dc", 0, 2.5, 1, .8)],
    "foil_flatten": [("ebe351f9", 0, .6, pitch, .3) for pitch in SCALE],
    "ult_foil_boom": [("bd1bb81b", .05, 4.0, 1, 1.0)],
}
PHOTOID = "76255dc9"  # one second long: stretched to the 2.2 s it has to fill
NUKE = ["a1f5856c", "d11061d5"]  # one second each: slowed down and overlapped into one long blast


def run(*args):
    done = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *args], capture_output=True, text=True, encoding="utf-8", errors="replace")
    if done.returncode:
        raise SystemExit(done.stderr[-500:])


def measure(path):
    out = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "ebur128=peak=true,volumedetect", "-f", "null", "-"],
                         capture_output=True, text=True, encoding="utf-8", errors="replace").stderr
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", out)[-1]), float(re.search(r"max_volume: (-?[\d.]+) dB", out).group(1))


def stored(upload, key):
    # Filed under its key, once, so the uploads folder is not needed again.
    name = next(n for n in os.listdir(UPLOADS) if n.startswith(upload))
    path = os.path.join(LIBRARY, "%s__%s.mp3" % (key, upload))
    if not os.path.exists(path):
        shutil.copy2(os.path.join(UPLOADS, name), path)
    return path


def keep_old(key, index):
    # The first sound ever replaced is the one worth keeping.
    current = os.path.join(OUT, "%s_%d.ogg" % (key, index))
    kept = os.path.join(OLD, os.path.basename(current))
    if not os.path.exists(kept) and os.path.exists(current):
        shutil.copy2(current, kept)
    return kept


def level(raw, key, index):
    # Short clips have no integrated loudness, so those are matched on peak.
    want, want_peak = measure(keep_old(key, index))
    have, have_peak = measure(raw)
    gain = want - have if want > -60.0 and have > -60.0 else want_peak - have_peak
    run("-i", raw, "-af", "volume=%.2fdB,alimiter=limit=0.95" % gain, "-c:a", "libvorbis", "-q:a", "6", os.path.join(OUT, "%s_%d.ogg" % (key, index)))
    print("%s_%d gain %.1f dB" % (key, index, gain))


def main():
    os.makedirs(OLD, exist_ok=True)
    temp = os.path.join(ROOT, "build", "lever", "batch_raw.wav")
    for key, takes in TAKES.items():
        for index, (upload, start, end, pitch, fade) in enumerate(takes):
            seconds = (end - start) / pitch
            shape = ("aresample=44100,atrim=%.3f:%.3f,asetpts=N/SR/TB,asetrate=%d,aresample=44100,afade=t=out:st=%.3f:d=%.3f"
                     % (start, end, int(44100 * pitch), seconds - fade, fade))
            run("-i", stored(upload, key), "-af", shape, "-ac", "2", temp)
            level(temp, key, index)
    # Played down an octave the drum alone sits too low to hear through a battle: the old bell rings over it.
    drum = os.path.join(OUT, "prime_beat_0.ogg")
    mixed = os.path.join(ROOT, "build", "lever", "prime_mix.ogg")
    run("-i", drum, "-i", os.path.join(OLD, "prime_beat_0.ogg"), "-filter_complex",
        "[0:a]aresample=44100,aformat=channel_layouts=stereo[a];[1:a]aresample=44100,aformat=channel_layouts=stereo[b];"
        "[a][b]amix=inputs=2:normalize=0:duration=longest,alimiter=limit=0.95[m]", "-map", "[m]", "-c:a", "libvorbis", "-q:a", "6", mixed)
    os.replace(mixed, drum)
    # The photon: stretched in time, not pitch, so it stays a thin bright thing.
    run("-i", stored(PHOTOID, "ult_photoid"), "-af", "aresample=44100,atempo=0.55,afade=t=out:st=1.5:d=0.3,apad=whole_dur=2.2", "-ac", "2", temp)
    level(temp, "ult_photoid", 0)
    # The nuke: the sharper take first, the darker one rolling in behind it.
    run("-i", stored(NUKE[0], "ult_nuke_boom"), "-i", stored(NUKE[1], "ult_nuke_boom"), "-filter_complex",
        "[0:a]aresample=44100,asetrate=26460,aresample=44100,aformat=channel_layouts=stereo[a];"
        "[1:a]aresample=44100,asetrate=24255,aresample=44100,aformat=channel_layouts=stereo,adelay=500|500[b];"
        "[a][b]amix=inputs=2:normalize=0:duration=longest,afade=t=out:st=1.8:d=0.55[m]", "-map", "[m]", temp)
    level(temp, "ult_nuke_boom", 0)
    os.remove(temp)


main()
