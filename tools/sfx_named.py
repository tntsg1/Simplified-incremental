"""Batch 4: the named body weapons (scripts/body_arsenal.gd) - real recordings only.

The first synthesised pass was rejected ("合成器有很重的 AI 味"), so every layer here is a
library recording from the Sonniss pool: cut (off/len), varispeed (pitch), reversed,
filtered, faded and placed in a small room - no oscillators, no generated noise.
The cast sound plays when the body fires; crystal_burst / quasar_jet / chrono_snap play
on the attack's second beat.
"""
from sfx_batch2 import S
from sfx_designed import L

O = "body"


def R(src, length, gain, delay=0.0, **kw):
    # A recording placed by hand (no transient snap): swells, tails and reversed takes.
    kw.setdefault("snap", False)
    return L(src, length, gain, delay, **kw)


NAMED = {
    # Tower salvo: four real launcher shots in quick succession, a firework whistle climbing.
    "body_salvo": S("天体 · 塔顶导弹齐射（真实录音）", O, .9, [
        L("Rocket Launcher - Shot", .45, -2, 0.0, lp=9000),
        L("Rocket Launcher - Shot", .45, -4, .08, pitch=1, lp=9000),
        L("Rocket Launcher - Shot", .45, -5, .16, pitch=-1, lp=9000),
        L("Rocket Launcher - Shot", .45, -6, .24, pitch=2, lp=9000),
        R("FIREWORKS_DR05", .6, -10, .18, hp=900, fade=.2)], room=.3, wet=.1, variants=2, pitches=(0, 1)),
    # Lunar tide: water swirling and drawing back over a low undertow.
    "body_tide": S("天体 · 潮汐隆起（真实录音）", O, 1.1, [
        R("Water-Swirled", .95, -2, 0.0, fade=.3),
        R("designed_water_transition", 1.0, -5, .05, off=.8, fade=.4),
        R("WaterRockMovement04", 1.0, -9, 0.0, lp=2500, fade=.4)], room=.35, wet=.12, variants=2, pitches=(0, -1)),
    # Kessler cloud: a slow metal rattle passing round, scrap bouncing off it.
    "body_kessler": S("天体 · 凯斯勒碎片云（真实录音）", O, 1.0, [
        R("METLMisc_Metal, Slow Whoosh, Rattle", .95, -2, fade=.3),
        L("Bouncing Metal Rattle", .4, -9, .22),
        L("Drop Fall Metal Rattle Scrap Debris_UC 10", .5, -11, .45)], variants=2, pitches=(0, 1)),
    # Induction spike: a falling whistle, a metal slam, an arc discharge and a magnetic buzz.
    "body_induction": S("天体 · 感应尖刺（真实录音）", O, 1.0, [
        R("whistle_med_R_to_L_001", .3, -6, 0.0, off=.5, fade=.06),
        L("Robot_Footstep_Metallic_Large_03", .4, -1, .26),
        L("electricity_surge_discharge", .55, -4, .28, fade=.2),
        R("DEFECT_Electro_Magnetic_29", .5, -11, .32, fade=.2)], room=.3, wet=.1, variants=2, pitches=(0, 1)),
    # Dyson flare: a deep fire whoosh with a growl, a torch sweeping past.
    "body_flare": S("天体 · 日珥抛射（真实录音）", O, 1.0, [
        L("texture_fire_whoosh", .9, -1, fade=.3),
        L("FIREWhsh_Whoosh Fire Deep", .9, -5, .03, fade=.3),
        L("torch_whoosh_20", .6, -9, .1)], room=.3, wet=.1, variants=2, pitches=(0, -1)),
    # Uranus crystal: ice cracking over metal, tiny ice pieces, a cube ticking in glass.
    "body_crystal": S("天体 · 晶体侵蚀（真实录音）", O, .8, [
        L("ice_crack_break_078", .5, -2),
        L("IceBlocks,impact,cracked", .45, -9, .15),
        L("Ice Cube In The Glass 09", .5, -12, .3)], room=.3, wet=.12, variants=2, pitches=(0, 2)),
    "body_crystal_burst": S("天体 · 晶体碎裂（真实录音）", O, .7, [
        L("glass_impact_break_small_014", .55, -2),
        L("Glass,Shards,Smash", .6, -6, .01),
        L("debris_ice_001", .5, -9, .04)], room=.35, wet=.15, variants=3, pitches=(0, 2, -2)),
    # Neptune's dark spot: a large swirling gust over an airy wind rush.
    "body_vortex": S("天体 · 大暗斑风暴（真实录音）", O, 1.3, [
        R("MAGIC AIR Large", 1.2, -2, 0.0, fade=.4),
        R("Airy-Whoosh Wind Gust 11", 1.2, -5, .05, off=.6, fade=.4),
        L("WINDDsgn_Wind, Rush", .9, -8, .2, lp=6000)], variants=2, pitches=(0, -1)),
    # Pluto-Charon bola: a doubled swing whoosh and one heavy, dull impact.
    "body_bola": S("天体 · 冥卫双星流星锤（真实录音）", O, .9, [
        L("Action Swirl Whoosh", .6, -2),
        L("Fast Action Swish", .35, -5, .12),
        L("Impact 021", .5, -4, .42, lp=3000)], variants=2, pitches=(0, -1)),
    # Golden record: a spinning whoosh and a metal disc ringing as it rolls.
    "body_record": S("天体 · 金唱片回旋（真实录音）", O, 1.1, [
        L("HKAP2 Spin Whoosh 2a", .4, -2),
        L("Vibrato Impact Snap Spin", .9, -7, .1, fade=.3),
        R("Hubcap Rolling Ring Out", .9, -9, .2, off=.3, hp=1500, fade=.4)], room=.3, wet=.15, variants=2, pitches=(0, 1)),
    # Lens magnifier: a struck wine glass, a wobbling cup, a metal ring blooming behind.
    "body_magnify": S("天体 · 引力放大镜（真实录音）", O, 1.0, [
        L("Wine Glass Hit Higher", .45, -4),
        L("Cup Wobbling,glass", .9, -5, .05, fade=.3),
        R("Swell_Metallic Ring_02", .9, -10, 0.0, off=.7, hp=2000, fade=.4)], room=.45, wet=.2, variants=2, pitches=(0, 2)),
    # Three-body suns: three fire whooshes overlapping, one flung away.
    "body_trisolar": S("天体 · 三体乱舞（真实录音）", O, 1.4, [
        L("torch_whoosh_20", .7, -3),
        L("texture_fire_whoosh", .8, -5, .25, pitch=-1, fade=.3),
        L("torch_whoosh_20", .7, -6, .5, pitch=1),
        R("Designed Fire - Swooshes", .8, -9, .6, off=.4, fade=.4)], room=.35, wet=.12, variants=2, pitches=(0, -1)),
    # Sirius hound: five stick whips in a row, each a little higher, each landing a tap.
    "body_hound": S("天体 · 天狼猎犬（真实录音）", O, .85, [
        *[L("Woodstick Swish 03", .22, -3 - i, i * .13, pitch=i) for i in range(5)],
        *[L("STICK HIT-07", .2, -14 - i, .07 + i * .13, pitch=i) for i in range(5)]], variants=2, pitches=(0, 1)),
    # Vega's net: a rope whoosh and fabric flutter, leather creaking, the net yanked shut.
    "body_loom": S("天体 · 织女织网（真实录音）", O, 2.0, [
        L("Whoosh_Source_Rope_03", .8, -2),
        L("Whoosh,Organic,Fabric,G", .4, -6, .15),
        L("Medieval Armor and Impacts/Leather", .7, -6, .8),
        L("Ball Hit Net", .35, -2, 1.3),
        L("Cartoon Airy Impact Creaks", .6, -9, 1.32)], room=.3, wet=.1, variants=2, pitches=(0, 1)),
    # Crab pulsar: eight gear clicks in strict rhythm over a breath of radio static.
    "body_pulsetrain": S("天体 · 脉冲星脉冲串（真实录音）", O, .8, [
        *[L("tiny_gears_small_mechanism_click_003", .08, -3 - (i % 2) * 2, i * .07, pitch=(i % 2) * 2) for i in range(8)],
        R("OldRadioTuningStaticNoise", .6, -15, 0.0, off=1.0, hp=2000, fade=.2)], variants=2, pitches=(0, 1)),
    # Virgo infall: the tail of a reversed swell, then one heavy impact and debris.
    "body_infall": S("天体 · 星系并合（真实录音）", O, 1.4, [
        R("Async Tonal Deep", .72, -4, 0.0, off=3.26, fade=.01),
        L("Impact 059", .6, -2, .72),
        L("Woosh Debris", .6, -9, .75)], room=.4, wet=.15, variants=2, pitches=(0, -1)),
    # Coma dark mine: a muffled underwater blast, far away and almost silent.
    "body_darkmine": S("天体 · 暗物质雷布设（真实录音）", O, .9, [
        L("explosion_underwater_", .8, -3, lp=1200, fade=.4),
        R("texture_sonar", .8, -13, 0.0, lp=3000, fade=.4)], room=.5, wet=.25, variants=2, pitches=(0, -2)),
    # Sloan wall: rock tumbling and an earthquake rumble, a stone slab locking in place.
    "body_wall": S("天体 · 宇宙纤维墙（真实录音）", O, 1.1, [
        R("rock tumble down debris long 06", .8, -4, 0.0, off=.5, fade=.3),
        R("earthquake_rumble_large_005", .9, -4, 0.0, off=2.0, lp=2000, fade=.3),
        L("stone_impact_015", .5, -2, .7)], room=.3, wet=.1, variants=2, pitches=(0, -1)),
    # Quasar: a motor spooling up into the roar of a jet take-off.
    "body_quasar": S("天体 · 吸积盘（真实录音）", O, 1.0, [
        R("motor_long_006", 1.0, -4, 0.0, off=3.5, fade=.1),
        R("AEROJet_Blast Off Clean", 1.0, -6, 0.0, off=7.3, fade=.1),
        R("MAGIC AIR Large", .9, -11, .1, fade=.3)], variants=2, pitches=(0, -1)),
    "body_quasar_jet": S("天体 · 类星体双极喷流（真实录音）", O, .8, [
        L("Vehicle5_BlastOff1", .7, -2, fade=.3),
        L("explosion_mortar_002", .7, -4, .01, fade=.3),
        L("explosion_outdoors_large_005", .7, -9, .02, lp=3000, fade=.3)], room=.35, wet=.12, variants=2, pitches=(0, 1)),
    # Time anchor: real clock ticks, each later and lower than the last, ending on a gear press.
    "body_chrono": S("天体 · 时间锚（真实录音）", O, 1.4, [
        *[L("Clock 070", .2, -2 - i, round(.1 * (i ** 1.5) * .55, 3), pitch=-i * 1.2) for i in range(6)],
        L("Cylinder Press 13", .5, -8, .92, lp=5000)], room=.45, wet=.2, variants=2, pitches=(0, -2)),
    "body_chrono_snap": S("天体 · 时间回弹（真实录音）", O, .8, [
        R("Action Swirl Whoosh", .35, -4, 0.0, reverse=True, fade=.01),
        L("MECHLtch_Click Deep Mechanism", .2, -2, .34),
        L("outer_cogwheel_multiple_hammer", .2, -6, .36),
        L("AssaultRifle_PickUp", .4, -6, .38)], room=.3, wet=.12, variants=2, pitches=(0, 2)),
    # Ghost protocol: radio static, a malfunction glitch, a broken tape, a motor forced round.
    "body_ghost": S("天体 · 认知劫持（真实录音）", O, .9, [
        R("OldRadioTuningStaticNoise", .3, -5, 0.0, off=.5, fade=.1),
        L("Malfunction Glitch Short BRSound-106", .5, -4, .1),
        L("Analog Glitch Broken Walkman", .45, -7, .3),
        L("Tower Deploy Hitech Robot Motor", .5, -6, .4)], variants=2, pitches=(0, 2)),
    # Grey goo: acid sizzling on metal, slime moving, fizz spreading.
    "body_goo": S("天体 · 灰蛊传染（真实录音）", O, 1.0, [
        L("CHEMICAL ACID Sizzle", .9, -2, fade=.3),
        L("Jelly,Movement,Gore", .4, -9, .15),
        R("Drink Pour Sparkler 02", .9, -8, .05, off=4.0, fade=.3)], variants=2, pitches=(0, 2)),
}


def apply(recipes):
    recipes.update(NAMED)
