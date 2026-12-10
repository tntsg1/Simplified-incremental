"""Replace the chapter jump's synthesized sounds and the droplet's charge with recordings from the local Sonniss pool.

Every candidate is cut, levelled to the sound it replaces and written to build/jump_sounds/candidates
for listening; the chosen one (CHOSEN, unless named) goes to assets/audio/sfx.
Usage: python tools/sfx_recorded.py [jump=B] [boss_death=C]
These keys are no longer built by tools/sfx_batch2.py or sfx_glory.py: do not rerun those for them.
"""
import json
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
POOL = "G:/audio_library/sonniss/files/"
OUT = os.path.join(ROOT, "assets", "audio", "sfx")
LISTEN = os.path.join(ROOT, "build", "jump_sounds", "candidates")
OLD = os.path.join(ROOT, "build", "jump_sounds", "old")
GDC18 = "Sonniss.com - GDC 2018 - Game Audio Bundle Part "
GDC17 = "Sonniss.com - GDC 2017 - Game Audio Bundle Part "
GDC19 = "Sonniss.com - GDC 2019 - Game Audio Bundle Part "
CANDIDATES = {  # key: [(letter, source, seconds)]
    "jump": [
        ("A", GDC18 + "2of8/Bluezone Corporation - KOSMONAUT - CINEMATIC/Bluezone_BC0238_transition_009.wav", 6.1),
        ("B", "Digital Rain Lab - Sci-Fi Transitions/SciFi_Transition_57.wav", 6.8),
        ("C", GDC18 + "2of8/InspectorJ - Abstract Spaceships/AbstractSpaceship_Flyby_Ascending_A04.wav", 7.4),
    ],
    # The nuke's launch, with no riser: the air simply dies away before the blast.
    "ult_nuke": [
        ("A", "Steampunk Weapons - Rocket Launcher - Shot - 04.wav", 1.4),
        ("B", "AEROJet_Blast Off Clean_344 Audio_Air Designed.wav", 1.4),
        ("C", "Vehicle5_BlastOff1.wav", 1.4),
    ],
    "ult_photoid": [
        ("A", "whistle_med_R_to_L_001.wav", 2.2),
        ("B", "Sci-Fi_FlyBy_18.wav", 2.2),
        ("C", "SCIWeap_Flyby Plasma J 01_RSCPC_SFEW.wav", 2.2),
    ],
    "boss_death": [
        ("A", GDC19 + "2of8/MatiasMacSD - Eradication - Small Pack/Planet_Explosion_High-12.wav", 6.0),
        ("B", GDC17 + "1of9/Bluezone Corporation - War Zone (Designed Explosions)/Bluezone-BC0214-explosion-whooshe-003.wav", 6.0),
        ("C", "Bluezone - Tank - Explosion Sound Effects/Bluezone_BC0271_explosion_outdoors_large_005.wav", 3.6),
    ],
}


# jump C climbs to its peak, boss_death A hits at once. ult_photoid A is final (TODO 521: the user settled on the
# library's recordings, no more auditions).
CHOSEN = {"jump": "C", "boss_death": "A", "ult_nuke": "B", "ult_photoid": "A"}


def loudness(path):
    run = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"],
                         capture_output=True, text=True, encoding="utf-8", errors="replace")
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", run.stderr)[-1])


def main():
    picks = dict(arg.split("=") for arg in sys.argv[1:])
    os.makedirs(LISTEN, exist_ok=True)
    os.makedirs(OLD, exist_ok=True)
    for key, options in CANDIDATES.items():
        current = os.path.join(OUT, key + "_0.ogg")
        kept = os.path.join(OLD, key + "_0.ogg")
        if not os.path.exists(kept):
            shutil.copy2(current, kept)
        target = loudness(kept)
        chosen = picks.get(key, CHOSEN[key])
        for letter, source, seconds in options:
            path = POOL + source
            if not os.path.exists(path):
                # The bundle folders sit one level deeper when kept whole.
                path = next(os.path.join(d, f) for d, _, fs in os.walk(POOL) for f in fs if f == os.path.basename(source))
            shape = "silenceremove=start_periods=1:start_threshold=-50dB,atrim=0:%.3f,asetpts=N/SR/TB,afade=t=out:st=%.3f:d=%.3f" % (seconds, seconds * .8, seconds * .2)
            cut = os.path.join(LISTEN, "%s_%s.ogg" % (key, letter))
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-af", shape, "-ar", "44100", "-ac", "2", "-c:a", "libvorbis", "-q:a", "6", cut], check=True)
            gain = target - loudness(cut)
            levelled = cut + ".tmp.ogg"
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", cut, "-af", "volume=%.2fdB,alimiter=limit=0.95" % gain, "-c:a", "libvorbis", "-q:a", "6", levelled], check=True)
            os.replace(levelled, cut)
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", cut, "-c:a", "libmp3lame", "-q:a", "2", cut[:-4] + ".mp3"], check=True)
            print(key, letter, "gain %.1f dB" % gain, "<- chosen" if letter == chosen else "")
            if letter == chosen:
                shutil.copy2(cut, current)
            os.remove(cut)



main()
