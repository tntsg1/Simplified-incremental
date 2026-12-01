"""Overclock sound candidates (data only): what replaces the rattling rapid-fire loop when every gun
runs faster (core lever x2, flywheel +50%). The user asked for no continuous layer: one sound as
the boost comes on, one as it runs out, and the guns themselves sounding hotter while it lasts
(a short electric tail on each shot). Real recordings only, by request (no synth layers).
Read by tools/sfx_overclock_candidates.py (audition files) and, once picked, tools/sfx_recipes.py.
"""

ARC_RISE = "Bit_Erosion_Blast_Powerup_01"
WARBLE = "Ambient_Warble_Powerup_03"
SURGE = "electricity_surge_discharge"
SIZZLE = "texture_sizzling_crackling_006"
SPELL = "Magic_Spells_CastShort_Electricity_General08"
DEVICE_UP = "Computer Device Power Up"
IGNITION = "click_ignition_002"
RELAY = "switch_on_042"
LATCH = "Deep Mechanism Latch Button Nearfield Thunk"
BULKHEAD = "steel bulkhead hit, low 01"
WEAPON_DOWN = "Weapon Power Down 04"
DOWN_SHORT = "PowerDown_DDM19"
DOWN_SOFT = "PowerDown_DDM40"
SWITCH_OFF = "Wall_Light_Double_Switch_Off"
HIGHTECH = "click_high_tech_mechanical_007"

# The boost coming on: a switch thrown, then power rushing up into the guns.
ON = {
    "on_a": {"note": "断路器合闸 + 电流冲上去 + 一点低沉落位", "len": .85, "pitches": [0, 1, -1], "room": .18,
             "layers": [{"src": IGNITION, "len": .3, "gain": 0, "snap": True},
                        {"src": ARC_RISE, "off": .95, "len": .55, "gain": -3, "fade_in": .12, "delay": .04},
                        {"src": BULKHEAD, "len": .5, "gain": -12, "lp": 1000, "snap": True}]},
    "on_b": {"note": "继电器咔哒 + 电弧噼啪 + 能量上扬", "len": .9, "pitches": [0, 1, -1], "room": .2,
             "layers": [{"src": RELAY, "len": .25, "gain": 0, "snap": True},
                        {"src": SURGE, "off": .3, "len": .4, "gain": -8, "hp": 900, "delay": .03},
                        {"src": WARBLE, "off": 1.0, "len": .75, "gain": -5, "fade_in": .1, "delay": .05}]},
    "on_c": {"note": "重型锁扣 + 设备通电嗡声 + 电火花", "len": .9, "pitches": [0, 1, -1], "room": .16,
             "layers": [{"src": LATCH, "len": .38, "gain": 0, "snap": True},
                        {"src": DEVICE_UP, "len": .85, "gain": -5, "delay": .04},
                        {"src": SIZZLE, "off": .6, "len": .3, "gain": -15, "hp": 2500, "delay": .1}]},
}

# The boost running out: power falling away, a switch let go.
OFF = {
    "off_a": {"note": "降频泄气：武器断电下坠 + 开关弹回", "len": 1.0, "pitches": [0, -1, 1], "room": .2,
              "layers": [{"src": WEAPON_DOWN, "off": .2, "len": 1.0, "gain": 0, "fade": .25},
                         {"src": SWITCH_OFF, "len": .3, "gain": -7, "snap": True, "delay": .02}]},
    "off_b": {"note": "断电下坠 + 余下的电火花慢慢熄", "len": .95, "pitches": [0, -1, 1], "room": .2,
              "layers": [{"src": DOWN_SHORT, "len": .78, "gain": 0},
                         {"src": SIZZLE, "off": 1.6, "len": .6, "gain": -16, "hp": 2500, "fade": .4, "delay": .1}]},
    "off_c": {"note": "短促断电 + 机械键松开", "len": .6, "pitches": [0, -1, 1], "room": .14,
              "layers": [{"src": DOWN_SOFT, "len": .5, "gain": 0, "fade": .12},
                         {"src": HIGHTECH, "off": .2, "len": .2, "gain": -8, "snap": True}]},
}

# On each shot while the boost runs: a short electric tail after the gun's own sound.
TAIL = {
    "tail_a": {"note": "每发炮声后一声短促电流“滋”（电火花噼啪）", "len": .2, "pitches": [0, 2, -1], "room": .1,
               "layers": [{"src": SIZZLE, "off": .5, "len": .16, "gain": 0, "hp": 1800, "fade": .06}],
               "swap": {"0": [{"off": .5}, {"off": 1.2}, {"off": 1.9}]}},
    "tail_b": {"note": "每发炮声后一声电能释放（更亮、更短）", "len": .18, "pitches": [0, 2, -1], "room": .1,
               "layers": [{"src": SPELL, "off": .05, "len": .16, "gain": 0, "hp": 1500, "fade": .07}]},
}

# The user's picks (2026-11-03): on B, off A, tail A. Game sounds overclock_on / overclock_off / overclock_tail.
PICKS = {"overclock_on": ON["on_b"], "overclock_off": OFF["off_a"], "overclock_tail": TAIL["tail_a"]}
