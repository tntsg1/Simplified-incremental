"""Batch 4: the named body weapons (scripts/body_arsenal.gd).

Each body that used to fire a line now has its own attack, so each gets its own voice.
Same house style as sfx_batch2.py: a synthesised core plus one or two library recordings
for texture. Timings follow the attack: the cast sound plays when the body fires, and
crystal_burst / quasar_jet / chrono_snap play on the attack's second beat.
"""
from sfx_batch2 import S, chord
from sfx_designed import C, K, L, N, T, Z

O = "body"

NAMED = {
    # Tower salvo: four hatch pops and rocket ignitions, staggered like the launch, then the climb.
    "body_salvo": S("天体 · 塔顶导弹齐射", O, .8, [
        *[N(3200, 900, .1, .3, -4 - i, delay=i * .08, attack=.004, lp=6000) for i in range(4)],
        *[K(180, 90, .03, .08, -8, delay=i * .08, sweep=.01) for i in range(4)],
        L("Rocket Launcher - Shot", .5, -8, lp=6000),
        N(500, 2600, .3, .6, -12, attack=.2, delay=.2, lp=4500)], variants=2, pitches=(0, 2)),
    # Moon tide: a slow swell of water and a sub that pulls back.
    "body_tide": S("天体 · 潮汐隆起", O, 1.0, [
        L("Water-Swirled", .9, -4, lp=5000),
        K(52, 30, .5, .95, -4, sweep=.4, drive=1.4),
        N(180, 900, .4, .9, -10, attack=.25, q=1.2, lp=2200)], room=.4, wet=.15, variants=2, pitches=(0, -2)),
    # Kessler cloud: metal shards set spinning, a rattle that keeps circling.
    "body_kessler": S("天体 · 凯斯勒碎片云", O, .9, [
        L("Metal, Slow Whoosh, Rattle", .8, -4, lp=7000),
        C(55, .7, .35, -6, 2500, seed=7),
        N(1200, 4000, .3, .8, -14, attack=.1, lp=6000)], variants=2, pitches=(0, 2)),
    # Induction spike: a falling whistle, the spike's thud, then a magnetic squeal and buzz.
    "body_induction": S("天体 · 感应尖刺", O, .9, [
        Z(3400, 900, .2, .26, -8, glide=.24, harm=2, lp=6000),
        K(140, 50, .08, .25, 0, delay=.26, drive=2.4),
        L("Electro_Magnetic_29", .5, -4, delay=.26, lp=7000),
        {"synth": "beat", "freq": 110, "beat": 30, "decay": .4, "len": .5, "gain": -10, "delay": .3}], variants=2, pitches=(0, 1)),
    # Dyson flare: the sphere vents a prominence - a fiery roar that arcs away.
    "body_flare": S("天体 · 日珥抛射", O, 1.0, [
        L("texture_fire_whoosh", .8, -2, lp=6000),
        L("Flyby Plasma", .6, -8, delay=.05),
        K(60, 30, .3, .8, -6, sweep=.3, drive=1.6),
        N(300, 1600, .5, .9, -12, attack=.15, lp=3000)], room=.35, wet=.12, variants=2, pitches=(0, -1)),
    # Uranus crystal: a seed of ice clicks in, then grains of growth.
    "body_crystal": S("天体 · 晶体侵蚀", O, .7, [
        L("ice_crack_break_002", .3, -4, lp=8000),
        *[T(f, .05, .12, -12 - i, delay=.12 + i * .07) for i, f in enumerate((2637, 3136, 3520, 4186, 3951))],
        N(6000, 9000, .2, .6, -18, attack=.2)], room=.3, wet=.15, variants=2, pitches=(0, 2)),
    "body_crystal_burst": S("天体 · 晶体碎裂", O, .6, [
        L("Glass_Crystal_Shatter", .5, -2, lp=9000),
        K(150, 60, .05, .15, -6, sweep=.02),
        *chord([2349, 2793, 3520], .2, .5, -10, spread=.02)], room=.35, wet=.18, variants=3, pitches=(0, 2, -2)),
    # Neptune's dark spot: a gust that keeps turning, with a deep storm under it.
    "body_vortex": S("天体 · 大暗斑风暴", O, 1.2, [
        L("Large Whoosh, Swirl, Wind Gust", 1.1, -2, lp=6000),
        {"synth": "beat", "freq": 62, "beat": 3, "decay": .9, "len": 1.1, "gain": -6},
        N(150, 700, .6, 1.1, -10, attack=.3, q=1.3, lp=1500)], variants=2, pitches=(0, -2)),
    # Pluto-Charon bola: two masses whirling past - a doubled swirl and a heavy whump.
    "body_bola": S("天体 · 冥卫双星流星锤", O, .8, [
        L("Action Swirl Whoosh", .6, -2),
        Z(260, 180, .3, .6, -10, glide=.4, voices=2, harm=3, lp=1500),
        K(85, 34, .14, .35, -4, delay=.08, drive=2.0)], variants=2, pitches=(0, -1)),
    # Golden record: a spinning disc whirs out, with a soft golden chord riding on it.
    "body_record": S("天体 · 金唱片回旋", O, 1.0, [
        {"synth": "beat", "freq": 330, "beat": 22, "decay": .8, "len": .9, "gain": -10},
        *chord([523, 659, 784], .7, .9, -8, spread=.04, fm=.2, ratio=2.0),
        L("Chime,Resonant Hit", .5, -10),
        N(1500, 5000, .4, .9, -16, attack=.15, lp=7000)], room=.45, wet=.2, variants=2, pitches=(0, 2)),
    # Lens magnifier: glassy focus - a tone that sharpens into a clear ring.
    "body_magnify": S("天体 · 引力放大镜", O, .9, [
        T(880, .6, .9, -6, glide=2, fm=.4, ratio=1.5),
        T(1760, .5, .8, -10, delay=.15),
        L("Clean,Crystal,Low", .5, -6),
        N(4000, 9000, .2, .5, -18, attack=.1)], room=.5, wet=.22, variants=2, pitches=(0, 3)),
    # Three-body suns: three detuned tones circling each other over a low burn.
    "body_trisolar": S("天体 · 三体乱舞", O, 1.3, [
        {"synth": "beat", "freq": 196, "beat": 5, "decay": 1.1, "len": 1.2, "gain": -8},
        {"synth": "beat", "freq": 247, "beat": 7, "decay": 1.0, "len": 1.2, "gain": -10},
        {"synth": "beat", "freq": 294, "beat": 9, "decay": .9, "len": 1.2, "gain": -12},
        L("texture_fire_whoosh", .9, -10, lp=4000),
        K(70, 34, .2, .5, -6)], room=.4, wet=.18, variants=2, pitches=(0, -2)),
    # Sirius hound: quick bright pounces, each a little higher.
    "body_hound": S("天体 · 天狼猎犬", O, .8, [
        *[Z(1400 + i * 260, 2400 + i * 300, .05, .12, -4 - i, glide=.04, delay=i * .13, harm=2, lp=7000) for i in range(5)],
        *[K(170, 80, .03, .07, -10, delay=.05 + i * .13, sweep=.01) for i in range(5)],
        L("Arcane_Spell_Doppler_Shift_03", .5, -12)], variants=2, pitches=(0, 2)),
    # Vega's loom: a harp-like weave strummed out, then the net pulled tight.
    "body_loom": S("天体 · 织女织网", O, 1.9, [
        *chord([392, 494, 587, 740, 880], .5, .8, -6, spread=.06, fm=.6, ratio=3.0),
        N(2000, 600, .2, .4, -10, delay=1.3, q=1.4, lp=4000),
        Z(600, 1800, .15, .45, -8, glide=.4, delay=1.3, harm=2, lp=4000),
        K(120, 50, .06, .2, -6, delay=1.78)], room=.4, wet=.18, variants=2, pitches=(0, 2)),
    # Crab pulsar: eight radio pulses in strict rhythm.
    "body_pulsetrain": S("天体 · 脉冲星脉冲串", O, .8, [
        *[T(1568 if i % 2 == 0 else 1397, .02, .05, -4 - (i % 2) * 2, delay=i * .07, fm=1.0, ratio=2.0) for i in range(8)],
        *[N(6000, 3000, .01, .03, -12, delay=i * .07) for i in range(8)],
        L("Shot Pulse YR 05", .4, -10)], variants=2, pitches=(0, 1)),
    # Virgo infall: everything rushes inward and merges in one bright chord.
    "body_infall": S("天体 · 星系并合", O, 1.2, [
        N(5000, 300, .5, .72, -4, reverse=True, lp=7000),
        Z(200, 900, .5, .72, -10, glide=.7, voices=3, harm=3, lp=3000),
        K(80, 30, .3, .5, 0, delay=.72, drive=2.0),
        *chord([330, 440, 554, 659], .4, .5, -8, delay=.72)], room=.5, wet=.2, variants=2, pitches=(0, -1)),
    # Coma dark mines: laid quietly - a low sonar breath, barely there.
    "body_darkmine": S("天体 · 暗物质雷布设", O, .8, [
        L("texture_sonar", .7, -6, lp=3000),
        *[T(110, .15, .25, -10 - i * 2, delay=i * .08) for i in range(5)]], room=.5, wet=.25, variants=2, pitches=(0, -2)),
    # Sloan wall: the filament rises with a deep metallic thud and a rumble.
    "body_wall": S("天体 · 宇宙纤维墙", O, 1.0, [
        L("Metal Hit Thud Thump Low Ring", .8, -2),
        K(50, 26, .5, .9, -4, sweep=.2, drive=1.8),
        N(120, 600, .4, .9, -12, attack=.1, q=1.2, lp=1200)], room=.4, wet=.15, variants=2, pitches=(0, -1)),
    # Quasar: an accretion disc spinning up - a rising hum before the jets.
    "body_quasar": S("天体 · 吸积盘", O, 1.0, [
        Z(120, 520, .9, 1.0, -4, glide=.95, voices=3, harm=4, lp=2500),
        {"synth": "beat", "freq": 82, "beat": 12, "decay": .9, "len": 1.0, "gain": -8},
        N(800, 3000, .6, 1.0, -14, attack=.5, lp=4000)], variants=2, pitches=(0, -1)),
    "body_quasar_jet": S("天体 · 类星体双极喷流", O, .7, [
        L("ArcPowerUpDesign04", .5, -4, lp=8000),
        Z(5200, 700, .1, .4, -4, glide=.06, voices=3, harm=4, lp=8000),
        K(70, 28, .2, .5, 0, drive=2.4),
        N(9000, 2000, .1, .4, -8)], room=.4, wet=.15, variants=2, pitches=(0, 1)),
    # Time anchor: a clock that slows almost to a stop.
    "body_chrono": S("天体 · 时间锚", O, 1.3, [
        *[T(1760, .02, .05, -4 - i, delay=.1 * (i ** 1.5) * .55, fm=.8, ratio=2.0) for i in range(6)],
        L("Clock 023", .8, -10),
        T(440, 1.0, 1.2, -10, glide=-12, fm=.3, ratio=1.5)], room=.5, wet=.22, variants=2, pitches=(0, -2)),
    "body_chrono_snap": S("天体 · 时间回弹", O, .7, [
        N(6000, 400, .3, .35, -4, reverse=True),
        K(110, 40, .12, .35, 0, delay=.34, drive=2.2),
        *[T(1760 + i * 220, .02, .05, -8, delay=.34 + i * .03) for i in range(6)]], room=.4, wet=.15, variants=2, pitches=(0, 2)),
    # Ghost protocol: the target's mind glitches and turns.
    "body_ghost": S("天体 · 认知劫持", O, .8, [
        L("BR_Glitch 047", .4, -2),
        T(620, .4, .7, -8, glide=-7, fm=2.0, ratio=1.41),
        Z(1800, 400, .2, .5, -10, glide=.4, harm=3, lp=4000)], variants=2, pitches=(0, 3)),
    # Grey goo: a crawling crackle and an acid sizzle that keeps spreading.
    "body_goo": S("天体 · 灰蛊传染", O, 1.0, [
        C(90, .9, .5, -4, 3000, seed=19),
        L("ACID Sizzle", .8, -6, lp=7000),
        N(2000, 6000, .5, .9, -16, attack=.3, lp=8000)], variants=2, pitches=(0, 2)),
}


def apply(recipes):
    recipes.update(NAMED)
