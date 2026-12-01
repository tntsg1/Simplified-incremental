"""The duel's own sounds, cut and layered from real recordings in the local Sonniss pool (no synth
layers, by request): the two firing consoles, the air wing and its pad, the coilgun turret, the
rounds striking home, the bombs and the orbital strike.

Writes assets/audio/sfx/<key>_<n>.ogg (three variants each) and merges only these keys' counts into
assets/audio/sfx/sfx_manifest.json (sfx_design.py's main() rebuilds that manifest from its own list,
which does not know these, so it is not used here). Any of them can later be replaced by an AI take
(docs/SFX_AI_PROMPTS_DUEL.md).

Run with the G: venv:
  G:/audio_library/venv/Scripts/python.exe tools/sfx_duel.py [key ...]
"""
import json
import os
import sys

import soundfile as sf

sys.path.insert(0, os.path.dirname(__file__))
from sfx_design import SR, render  # noqa: E402

SFX = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "sfx")

COCK = "Heavy Mech Cock 03"
BULKHEAD = "steel bulkhead hit, low 01"
THUNK = "Deep Mechanism Latch Button Nearfield Thunk"
RELOAD = "Reload Compact O 01"
GEARS = "tiny_gears_small_mechanism_click_003"
RECOIL = "Recoil Blast 2"
ARTILLERY = "tank_artillery_cannon_shot_012"
BOLT = "Bolt_Lock_Loose_Handling_03"
CLATTER = "Metal Impact Smash Move 07"
HIGHTECH = "click_high_tech_mechanical_007"
ANVIL = "anvil_impact_005"
KNOB = "Electronic_Knob"
BAY_LOCK = "Bay Door_Lock Down_Large_01"
METAL_HIT = "cinematic_metal_impact_050"
DIAL = "Phoropter"
FLYBY = "Sci-Fi_FlyBy_18"
PASS_LOW = "WHOOSH PASS SF LOW"
HEAVY_SHOT = "Heavyweapon12 Shot 04"
GUN_SHOT = "sci_fi_weapon_gun_shot_008"
RICOCHET = "Ricochet Hits 01"
BULLET = "Bullet Impact 16"
EXPLOSION = "explosion_outdoors_large_005"
BIG_BLAST = "Big Blast 4"
DEBRIS = "debris_falling_rock_dust_002"
LOW_BOOM = "Low Boom 3"
CINE_HIT = "Cinematic Hit 2"
RUMBLE = "earthquake_rumble_large_005"
ALARM = "retrofuturistic_computer_alarm_005"
LASER_ON = "Activate Laser"
TRAJECTORY = "shell_trajectory_004"
INCOMING = "Incoming Fire"
DISTORTED = "Impact_Boom_Distorted_02"
SUB_DROP = "Sub Drop 2"
MORTAR = "Mortar Explosion 08"
COILGUN = "sci_fi_weapon_cannon_shot_002"
LASER_BLAST = "Laser_Cannon_Blast_2"
SERVO = "Servo_Motor"
STEAM_HIT = "heavy_impact_011"
DRONE_BLAST = "combat_drone_weapon_explosion_004"
FOOTSTEP = "Robot_Footstep_Metallic_Large_03"
LIFTOFF = "AEROJet_Blast Off Clean"
SCRAP_HIT = "Hit Impact Hard Metal Scrap Debris_UC 01"
SCRAP_SOFT = "Hit Impact Metal Scrap Debris_UC 06"
CHAINMAIL = "Chainmail_Impact_Hard_03"
LATCHLOCKER = "Latchlocker"
GEARS_FINE = "small_mechanism_click_complex_011"
HUBCAP = "Hubcap Rolling Ring Out 03"
CHAIN = "Dog_Chain-Hits"
INTERFACE = "click_high_tech_interface_001"
FIRE_GROWL = "FIREWhsh_Whoosh Fire Deep Growl"
FIRE_WHOOSH = "fire_whoosh_003"
SIZZLE = "texture_sizzling_crackling_006"
BEAM = "Laser_Beam_004"
SURGE = "electricity_surge_discharge"
ELEC_HIT = "ELECMisc_Impact Electric Tonal"
FLARE_SHOT = "flare_shot_explosion_003"
ROCKET = "Rocket Launcher - Shot - 04"
BRAAM = "Braam 004"
RISER = "Riser 9"
MECH_SHOT = "annihilation_mech_weapon_scifi_shot_004"
DS_SHOT = "DS_Heavy_03_NoReverb_Shot-2"
FLYBY_BULLET = "bullet_flyby_fast_05"
THORIUM = "thorium_cinematic_trailer_impact_023"
ASYNC_HIT = "Async_Impact2"
BRAAM_HI = "Braam 029"
WHISTLE = "whistle_med_R_to_L_001"
RUST_HIT = "dry hard metal impact with rust debris 20"
BEEP = "Beep.wav"
LASER_BLAST = "Laser_Cannon_Blast_2"
MAGIC_ELEC = "Magic_Spells_CastShort_Electricity"


def rattle(src, count, every, length, gain=0.0, extra=None):
    # A burst built from one real shot laid down again and again: a gun's rate of fire from a recording.
    out = []
    for i in range(count):
        layer = {"src": src, "len": length, "gain": gain - (0.0 if i % 3 == 0 else 1.5), "snap": True, "delay": i * every, "fade": .03}
        if extra and i % extra[0] == 0:
            out.append(dict(extra[1], delay=i * every))
        out.append(layer)
    return out

SOUNDS = {
    # The left's console: the stick slammed into the end of its gate. Bright and jangling: a hard scrap-
    # metal clank, the cocking crunch under it, chain-mail rattling off it.
    "duel_stick": {"len": .42, "pitches": [0, 1, -1], "lufs": -15, "room": .06, "harsh": 0.0,
                   "swap": {"0": [{"slice": 0}, {"slice": 1}, {"slice": 2}]},
                   "layers": [{"src": SCRAP_HIT, "len": .4, "gain": 0, "snap": True},
                              {"src": COCK, "len": .25, "gain": -4, "snap": True},
                              {"src": CHAINMAIL, "len": .4, "gain": -7, "hp": 1800, "delay": .015},
                              {"src": BULKHEAD, "len": .25, "gain": -12, "hp": 90, "snap": True}]},
    # The stick knocking over one of its slot's detents on the way out.
    "duel_notch": {"len": .14, "pitches": [0, 2, -1], "lufs": -20, "harsh": 0.0,
                   "swap": {"0": [{"slice": 0}, {"slice": 1}, {"slice": 2}]},
                   "layers": [{"src": LATCHLOCKER, "len": .12, "gain": 0, "snap": True},
                              {"src": GEARS, "len": .1, "gain": -6, "snap": True}]},
    # The lock collar turning its gap to the slot.
    "duel_collar": {"len": .2, "pitches": [0, 1, -1], "lufs": -23, "harsh": 0.0,
                    "layers": [{"src": GEARS_FINE, "len": .2, "gain": 0, "snap": True}]},
    # A slot's sprung flap snapping shut behind the stick.
    "duel_flap": {"len": .16, "pitches": [3, 5, 2], "lufs": -25, "harsh": 0.0,
                  "layers": [{"src": INTERFACE, "len": .15, "gain": 0, "snap": True}]},
    # A round pushed down into the breech.
    "duel_round": {"len": .22, "pitches": [0, 2, -1], "lufs": -19, "harsh": 0.0,
                   "layers": [{"src": RELOAD, "len": .16, "gain": 0, "snap": True},
                              {"src": SCRAP_SOFT, "len": .2, "gain": -8, "hp": 1200, "snap": True},
                              {"src": GEARS, "len": .12, "gain": -6, "snap": True}]},
    # The string done: the bolt slams home and the breech fires.
    "duel_breech": {"len": .85, "pitches": [0, -1, 1], "lufs": -14, "room": .15, "group": "weapon",
                    "layers": [{"src": COCK, "len": .3, "gain": 0, "snap": True},
                               {"src": RECOIL, "len": .7, "gain": -3, "snap": True, "delay": .03},
                               {"src": ARTILLERY, "len": .8, "gain": -7, "lp": 2500, "snap": True, "delay": .03}]},
    # A wrong key: the rounds thrown out of the breech and clattering away.
    "duel_eject": {"len": .7, "pitches": [0, -1, 1], "lufs": -18,
                   "layers": [{"src": BOLT, "len": .5, "gain": 0},
                              {"src": CLATTER, "len": .45, "gain": -9, "hp": 1500, "delay": .12}]},
    # The right's console: the heavy dial hitting its stop: a precise clack, the steel ringing, a chain
    # jingling in it.
    "duel_dial": {"len": .45, "pitches": [0, 1, -1], "lufs": -15, "room": .08, "harsh": 0.0,
                  "swap": {"2": [{"slice": 1}, {"slice": 3}, {"slice": 5}]},
                  "layers": [{"src": HIGHTECH, "len": .25, "gain": 0, "snap": True},
                             {"src": HUBCAP, "len": .45, "gain": -7, "hp": 1400, "snap": True, "fade": .2},
                             {"src": CHAIN, "len": .35, "gain": -9, "hp": 1500, "snap": True},
                             {"src": ANVIL, "len": .3, "gain": -12, "snap": True}]},
    # The string done: the lock ring rings home.
    "duel_lock": {"len": .9, "pitches": [0, -1, 1], "lufs": -15, "room": .18,
                  "layers": [{"src": BAY_LOCK, "off": 1.3, "len": .9, "gain": 0},
                             {"src": METAL_HIT, "len": .8, "gain": -8, "lp": 1500, "snap": True}]},
    # The dial wound back to zero on its ratchet.
    "duel_ratchet": {"len": .45, "pitches": [0, 1, -1], "lufs": -20,
                     "layers": [{"src": DIAL, "len": .42, "gain": 0}]},
    # The air wing going over on its run: a fast pass with a low body under it.
    "duel_pass": {"len": 1.8, "pitches": [0, -1, 1], "lufs": -15, "snap": False,
                  "layers": [{"src": FLYBY, "off": .3, "len": 1.8, "gain": 0, "fade_in": .15, "fade": .4},
                             {"src": PASS_LOW, "len": 1.5, "gain": -4, "delay": .15, "fade": .4}]},
    # Its cannon: a heavy rapid round.
    "duel_cannon": {"len": .38, "pitches": [0, 1, -1], "lufs": -17, "group": "weapon",
                    "layers": [{"src": HEAVY_SHOT, "len": .35, "gain": 0, "snap": True},
                               {"src": GUN_SHOT, "len": .3, "gain": -5, "hp": 400, "snap": True}]},
    # A round striking home: the hit and the ricochet off it.
    "duel_hit": {"len": .42, "pitches": [0, 2, -2], "lufs": -19,
                 "swap": {"0": [{"slice": 0}, {"slice": 1}, {"slice": 2}]},
                 "layers": [{"src": RICOCHET, "len": .42, "gain": -2, "snap": True},
                            {"src": BULLET, "len": .25, "gain": 0, "snap": True}]},
    # A bomb of the carpet, a drone, a wreck going in.
    "duel_bomb": {"len": 1.4, "pitches": [0, -1, 1], "lufs": -14, "room": .12, "group": "weapon",
                  "layers": [{"src": EXPLOSION, "len": 1.4, "gain": 0, "snap": True, "fade": .4},
                             {"src": BIG_BLAST, "len": 1.0, "gain": -4, "snap": True},
                             {"src": DEBRIS, "len": 1.0, "gain": -13, "delay": .2}]},
    # The heavy bomb: the blast, the ground thump, the rumble of the cloud going up.
    "duel_heavy": {"len": 3.6, "pitches": [0, -1], "lufs": -10, "prenorm": True, "tail": 1.2,
                   "layers": [{"src": EXPLOSION, "len": 3.3, "gain": 0, "snap": True, "fade": .8},
                              {"src": LOW_BOOM, "len": 2.4, "gain": -2, "snap": True},
                              {"src": CINE_HIT, "len": 2.5, "gain": -6, "snap": True},
                              {"src": RUMBLE, "off": 1.0, "len": 3.0, "gain": -9, "lp": 600, "fade_in": .3, "delay": .3}]},
    # The orbital designator locking on.
    "duel_lock_on": {"len": .6, "pitches": [0], "lufs": -18,
                     "layers": [{"src": ALARM, "len": .55, "gain": -2},
                                {"src": LASER_ON, "len": .5, "gain": -6}]},
    # The round coming down out of orbit: a rising scream.
    "duel_incoming": {"len": 1.6, "pitches": [0, 1], "lufs": -14, "snap": False,
                      "layers": [{"src": TRAJECTORY, "len": 1.6, "gain": 0, "fade_in": .6, "fade": .05},
                                 {"src": INCOMING, "len": 1.1, "gain": -6, "delay": .5, "fade": .05}]},
    # The orbital hit.
    "duel_orbital": {"len": 4.0, "pitches": [0, -1], "lufs": -9, "prenorm": True, "tail": 1.4, "room": .2,
                     "layers": [{"src": CINE_HIT, "len": 3.5, "gain": 0, "snap": True, "fade": .8},
                                {"src": DISTORTED, "len": 3.5, "gain": -3, "snap": True, "fade": .8},
                                {"src": MORTAR, "len": 2.0, "gain": -3, "snap": True},
                                {"src": SUB_DROP, "len": 3.5, "gain": -5, "snap": True},
                                {"src": DEBRIS, "len": 2.0, "gain": -11, "delay": .4}]},
    # The coilgun turret's shot.
    "duel_coilgun": {"len": .5, "pitches": [0, 1, -1], "lufs": -19, "group": "weapon",
                     "layers": [{"src": COILGUN, "len": .45, "gain": 0, "snap": True},
                                {"src": LASER_BLAST, "len": .4, "gain": -9, "hp": 800, "snap": True}]},
    # The turret digging in and rising on its mast.
    "duel_deploy": {"len": 1.1, "pitches": [0, -1, 1], "lufs": -17,
                    "layers": [{"src": SERVO, "len": .8, "gain": 0},
                               {"src": STEAM_HIT, "len": .6, "gain": -3, "snap": True, "delay": .45}]},
    # A drone striking.
    "duel_drone_hit": {"len": .9, "pitches": [0, 1, -1], "lufs": -16, "group": "weapon",
                       "layers": [{"src": DRONE_BLAST, "len": .9, "gain": 0, "snap": True, "fade": .3}]},
    # The air wing touching down on its pad.
    "duel_touchdown": {"len": .6, "pitches": [0, -1], "lufs": -17,
                       "swap": {"0": [{"slice": 0}, {"slice": 3}]},
                       "layers": [{"src": FOOTSTEP, "len": .55, "gain": 0, "snap": True},
                                  {"src": BULKHEAD, "len": .5, "gain": -8, "lp": 800, "snap": True}]},
    # The loader arm clamping a munition home under it.
    "duel_load": {"len": .5, "pitches": [0, 1, -1], "lufs": -18,
                  "layers": [{"src": COCK, "len": .3, "gain": 0, "pitch": -3, "snap": True},
                             {"src": GEARS, "len": .3, "gain": -5, "delay": .06}]},
    # Lifting off the pad on full thrust.
    "duel_liftoff": {"len": 2.0, "pitches": [0, -1], "lufs": -16, "snap": False,
                     "layers": [{"src": LIFTOFF, "off": 6.3, "len": 2.0, "gain": 0, "fade_in": .25, "fade": .5}]},
    # The cluster canister bursting open over them.
    "duel_burst": {"len": .6, "pitches": [0, 1, -1], "lufs": -16, "harsh": 0.0,
                   "layers": [{"src": FLARE_SHOT, "len": .55, "gain": 0, "snap": True},
                              {"src": SCRAP_SOFT, "len": .4, "gain": -8, "hp": 1500, "snap": True}]},
    # A rocket off the wing's rails.
    "duel_rocket": {"len": .9, "pitches": [0, 1, 2], "lufs": -17, "snap": False,
                    "layers": [{"src": ROCKET, "len": .9, "gain": 0, "fade": .3}]},
    # Napalm catching: the fireball rolling up and the burning after it.
    "duel_napalm": {"len": 2.0, "pitches": [0, -1, 1], "lufs": -14, "room": .1,
                    "layers": [{"src": FIRE_GROWL, "len": 1.8, "gain": 0, "snap": True, "fade": .6},
                               {"src": FIRE_WHOOSH, "len": 1.6, "gain": -4, "snap": True, "fade": .6},
                               {"src": SIZZLE, "len": 1.8, "gain": -10, "delay": .3, "fade": .6}]},
    # The orbital laser burning down: a beam held for seconds, a fire under it.
    "duel_laser": {"len": 3.8, "pitches": [0, -1], "lufs": -14, "snap": False, "tail": .6,
                   "layers": [{"src": BEAM, "len": 2.2, "gain": 0, "fade_in": .05, "fade": .2},
                              {"src": BEAM, "slice": 1, "len": 2.0, "gain": -2, "delay": 1.7, "fade": .5},
                              {"src": SIZZLE, "len": 2.6, "gain": -8, "delay": .2, "fade": .6},
                              {"src": SURGE, "len": 3.4, "gain": -12, "hp": 1200, "fade": .6}]},
    # The heavy orbital gun charging up in orbit before the longest warning there is.
    "duel_rail_charge": {"len": 3.4, "pitches": [0], "lufs": -15, "snap": False, "tail": .2,
                         "layers": [{"src": BRAAM, "len": 3.4, "gain": 0, "fade_in": .4, "fade": .2},
                                    {"src": RISER, "off": 1.2, "len": 3.2, "gain": -5, "fade_in": .6, "fade": .1}]},
    # The mortar's tube thumping a shell up.
    "duel_mortar": {"len": .7, "pitches": [0, -1, 1], "lufs": -16, "group": "weapon",
                    "layers": [{"src": RECOIL, "len": .6, "gain": 0, "pitch": -4, "snap": True},
                               {"src": ARTILLERY, "len": .6, "gain": -6, "lp": 1800, "snap": True},
                               {"src": COCK, "len": .25, "gain": -10, "snap": True, "delay": .25}]},
    # The arc tower's bolt.
    "duel_zap": {"len": .6, "pitches": [0, 2, -1], "lufs": -17, "harsh": 0.0,
                 "layers": [{"src": ELEC_HIT, "len": .55, "gain": 0, "snap": True, "fade": .25},
                            {"src": SURGE, "off": .3, "len": .4, "gain": -6, "hp": 1500, "snap": True}]},
    # The strafing run's cannon: a long tearing burst.
    "duel_brrt": {"len": 1.45, "pitches": [0, 1, -1], "lufs": -12, "harsh": -2.0, "snap": False, "tail": .3,
                  "layers": rattle(GUN_SHOT, 30, .042, .14, 0.0, (4, {"src": HEAVY_SHOT, "len": .2, "gain": -4, "snap": True}))},
    # The orbital gatling: a machine-gun rain from the sky.
    "duel_minigun": {"len": 1.8, "pitches": [0, 1, -1], "lufs": -14, "harsh": -2.0, "snap": False, "tail": .3,
                     "layers": rattle(DS_SHOT, 42, .038, .1, 0.0, (5, {"src": FLYBY_BULLET, "len": .3, "gain": -8}))},
    # The one-ton bomb going off: the biggest thing on the field.
    "duel_ton": {"len": 5.0, "pitches": [0, -1], "lufs": -8, "prenorm": True, "tail": 2.0, "room": .2,
                 "layers": [{"src": THORIUM, "len": 1.6, "gain": 0, "snap": True},
                            {"src": EXPLOSION, "len": 3.3, "gain": -1, "snap": True, "fade": 1.0},
                            {"src": DISTORTED, "len": 4.0, "gain": -3, "snap": True, "fade": 1.2},
                            {"src": SUB_DROP, "len": 4.5, "gain": -3, "snap": True},
                            {"src": ASYNC_HIT, "len": 5.0, "gain": -6, "snap": True, "fade": 1.5},
                            {"src": RUMBLE, "off": 1.0, "len": 3.5, "gain": -9, "lp": 500, "delay": .4, "fade": 1.0}]},
    # The bomb driving into the ground before it goes.
    "duel_stick_in": {"len": .9, "pitches": [0, -1], "lufs": -13, "harsh": 0.0,
                      "layers": [{"src": RUST_HIT, "len": .8, "gain": 0, "snap": True, "fade": .3},
                                 {"src": FOOTSTEP, "len": .5, "gain": -3, "pitch": -5, "snap": True},
                                 {"src": DEBRIS, "len": .8, "gain": -10, "delay": .05}]},
    # Its fuse ticking.
    "duel_beep": {"len": .25, "pitches": [0, 2, 4], "lufs": -18, "harsh": 0.0,
                  "layers": [{"src": BEEP, "slice": 1, "len": .2, "gain": 0, "snap": True}]},
    # A mortar shell whistling down.
    "duel_whistle": {"len": 1.3, "pitches": [0, 1, -1], "lufs": -19, "snap": False,
                     "layers": [{"src": WHISTLE, "off": .4, "len": 1.3, "gain": 0, "fade_in": .1, "fade": .2}]},
    # The orbital round breaking the sound barrier just before it hits.
    "duel_crack": {"len": .45, "pitches": [0, 1], "lufs": -13, "harsh": 0.0,
                   "layers": [{"src": FLYBY_BULLET, "len": .4, "gain": 0},
                              {"src": RECOIL, "len": .35, "gain": -4, "pitch": 4, "snap": True, "delay": .08}]},
    # The EMP going off: a crackling electric blast.
    "duel_emp": {"len": 2.0, "pitches": [0, -1], "lufs": -12, "harsh": 0.0, "room": .15,
                 "layers": [{"src": ELEC_HIT, "len": 1.8, "gain": 0, "snap": True, "fade": .6},
                            {"src": SURGE, "len": 1.9, "gain": -3, "fade": .6},
                            {"src": MAGIC_ELEC, "len": 1.4, "gain": -5, "snap": True, "fade": .5},
                            {"src": SUB_DROP, "len": 1.5, "gain": -8, "snap": True}]},
    # The orbital laser: a held plasma blast with the ground frying under it.
    "duel_laser2": {"len": 4.2, "pitches": [0, -1], "lufs": -12, "snap": False, "tail": .7,
                    "layers": [{"src": LASER_BLAST, "off": .8, "len": 4.0, "gain": 0, "fade_in": .04, "fade": .6},
                               {"src": BRAAM_HI, "len": 4.0, "gain": -6, "lp": 900, "fade": .8},
                               {"src": SIZZLE, "len": 2.6, "gain": -9, "delay": .3, "fade": .6},
                               {"src": SIZZLE, "len": 1.4, "gain": -10, "delay": 2.6, "fade": .6}]},
}


def main(keys):
    manifest_path = os.path.join(SFX, "sfx_manifest.json")
    counts = json.load(open(manifest_path, encoding="utf-8"))
    for key, spec in SOUNDS.items():
        if keys and key not in keys:
            continue
        spec = dict(spec)
        spec.setdefault("group", "reward")
        n = 3
        for v in range(n):
            sf.write(os.path.join(SFX, f"{key}_{v}.ogg"), render(spec, v), SR, format="OGG", subtype="VORBIS")
        counts[key] = n
        print("SFX", key, n)
    json.dump(counts, open(manifest_path, "w", encoding="utf-8"), indent=1, sort_keys=True)


if __name__ == "__main__":
    main(sys.argv[1:])
