"""Every game sound as a prompt for an AI sound-effect generator, written to docs/SFX_AI_PROMPTS_ALL.md.

The prompts describe real physical sources and how they were recorded: "cinematic", "trailer" and
"sci-fi" in a prompt are what bring the synthesised sound back. The named body weapons reuse
tools/sfx_ai_prompts.py, and the sounds still waiting on takes reuse docs/SFX_AI_PROMPTS_LEVER.md.

Usage: python tools/sfx_ai_prompts_all.py
"""
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
sys.path.insert(0, os.path.dirname(__file__))
from sfx_ai_prompts import PROMPTS as BODY_PROMPTS

OUT = os.path.join(ROOT, "docs", "SFX_AI_PROMPTS_ALL.md")
END = " No music, no voices."
# Already the user's own takes or picked real recordings: nothing to generate.
DONE = ["lever_pop", "lever_notch", "lever_slip", "lever_thunk", "lever_slam", "code_key", "gear_loop", "engine_loop", "ult_droplet", "coin_jackpot"]
LEVER_DOC = ["code_wrong", "core_knock", "last_blow", "engine_start", "core_shell"]
# Variants wanted of the sounds that are not in the game yet.
NEW_COUNT = {"hammer_blow": 2, "cable_strand": 3, "wrench_ratchet": 2, "button_press": 2}
BODY_NAMES = {
    "body_salvo": "塔顶导弹齐射", "body_tide": "潮汐隆起", "body_kessler": "凯斯勒碎片云", "body_induction": "感应尖刺", "body_flare": "日珥抛射",
    "body_crystal": "晶体侵蚀", "body_crystal_burst": "晶体碎裂", "body_vortex": "大暗斑风暴", "body_bola": "冥卫双星流星锤", "body_record": "金唱片回旋",
    "body_magnify": "引力放大镜", "body_trisolar": "三体乱舞", "body_hound": "天狼猎犬", "body_loom": "织女织网", "body_pulsetrain": "脉冲星脉冲串",
    "body_infall": "星系并合", "body_darkmine": "暗物质雷布设", "body_wall": "宇宙纤维墙", "body_quasar": "吸积盘", "body_quasar_jet": "类星体双极喷流",
    "body_chrono": "时间锚", "body_chrono_snap": "时间回弹", "body_ghost": "认知劫持", "body_goo": "灰蛊传染",
}
# (group title, note, [(key, name, seconds to generate, note, prompt)])
GROUPS = [
    ("第一组：核弹（优先）", "", [
        ("ult_nuke_boom", "核弹起爆", 5.0, "全游戏最大的一声。真实核爆听感是一声撕裂后长长的滚雷，不是电影里的“咚”。",
         "Real field recording of an enormous bomb detonation heard from several kilometres away across open desert: one violent crack of the shock front hitting the microphone, then deep slow rolling thunder that tumbles and recedes across the landscape, with dust and small debris pattering down at the end. Natural outdoor air, real low end, slight wind distortion on the microphone."),
        ("ult_nuke", "核弹发射与飞行", 1.5, "起爆时会被切断。",
         "A heavy ballistic rocket igniting and climbing away: a sharp ignition crack, a violent ragged rocket roar pulling quickly upward and thinning into a distant whistle, then the air going almost silent. Real outdoor rocket launch recording."),
    ]),
    ("第二组：其他大招", "", [
        ("ult_photoid", "光粒显形与逼近", 2.2, "孤零零一颗粒子飞来，越近越紧。",
         "A wet finger circling the rim of a crystal glass, one thin pure ringing tone slowly rising in pitch and pressure, with faint high air hiss building behind it. Very sparse and lonely, close microphone."),
        ("ult_photoid_boom", "光粒命中", 2.2, "",
         "A steel plate struck by a supersonic slug: one blinding sharp metallic crack, a deep ground-shaking thud under it, and a long clean bell-like ring fading away. Real impact recording."),
        ("ult_droplet_boom", "水滴贯穿", 0.5, "",
         "An extremely fast projectile passing the microphone: a razor-thin supersonic whip crack with a short tearing of air and a hard thud at the very end. Real ballistic recording, dry."),
        ("drop_arrive", "水滴抵达定格", 1.5, "",
         "A heavy glass sphere slamming into a steel anvil: a hard sharp crack, a deep thud felt in the chest, glass fragments falling, and one thin high ring left hanging in the air."),
        ("drop_shatter", "水滴贯穿后目标碎裂", 0.5, "极频繁，要短且清脆。",
         "A single small crystal shattering on stone: one crisp glassy break with a tiny low knock under it, very short, no tail."),
        ("ult_foil", "一向箔展开", 2.0, "安静、庄重，声音像被慢慢抽走。",
         "A huge sheet of thin metal foil being slowly unrolled in a cathedral: faint shimmering metal rustle, a very low organ pipe swelling underneath, air slowly being drawn out of the room."),
        ("ult_foil_boom", "一向箔降维", 3.0, "",
         "A giant cathedral organ pipe sounding one enormous low note as a vast sheet of steel collapses flat with a single deep boom, the air pressed out in one long exhale, and the stone room ringing afterwards."),
        ("foil_flatten", "目标被压平", 0.5, "四个变体，音高依次升高，连起来像一串钟。",
         "A single small tubular bell struck once with a soft mallet: clean, bright and short, natural decay, recorded close."),
        ("ult_fourier", "傅里叶采样", 1.2, "",
         "Two slow strikes on a large bronze temple bell, quiet and solemn, with the hum of the bell lingering in a stone hall."),
        ("fourier_note", "笔尖扫过目标", 0.6, "游戏里会逐个升高音高，这里只要一个单音。",
         "One note on a wooden and metal glockenspiel struck with a soft mallet, pure and warm, short natural decay, dry recording."),
        ("ult_fourier_boom", "傅里叶画完", 3.0, "",
         "A large peal of bronze cathedral bells ringing together in one great swell, with long stone-hall reverberation slowly dying away. Real bell tower recording."),
        ("ult_prime", "质数启动", 0.6, "",
         "A five-stroke roll on a large war drum, each hit heavier than the last, leather and wood, close in a big room."),
        ("prime_beat", "质数每拍", 0.9, "游戏里逐拍升高音高。",
         "One huge timpani stroke with a soft metal bell tapped on top, deep and round, natural decay in a concert hall."),
        ("prime_finale", "质数终拍", 3.0, "",
         "A massive final hit on every drum of a taiko ensemble at once with cathedral bells ringing out over it and the hall roaring with the decay."),
        ("ult_mandelbrot", "曼德博分形展开", 3.5, "",
         "Dozens of tuning forks being struck one after another and left ringing, overlapping into a thick slowly widening shimmer of metal, recorded in a tiled room."),
        ("ult_mandelbrot_boom", "分形吞没全场", 2.2, "",
         "A deep gong struck very hard in a large hall, the note swelling and bending downward as a rush of air falls away beneath it."),
        ("ult_lightspeed", "降低光速", 6.0, "时间凝滞，整段慢慢压低。",
         "A heavy industrial flywheel slowly coasting down in an empty concrete hall, its deep hum sinking lower and lower, every small sound stretched and thick as if heard underwater."),
        ("ult_lightspeed_boom", "光速恢复", 3.0, "",
         "A huge turbine spooling back up from silence in two seconds with a rising roar of air, ending in one hard rush that blows past the microphone."),
        ("ult_pi", "改写 π", 2.0, "现实卡顿，像机器出了错。",
         "An old mechanical calculator jamming: gears stuttering, relays chattering unevenly, a tape recorder dragging and warping in pitch, metal parts catching and slipping."),
        ("ult_pi_boom", "几何崩塌", 2.6, "",
         "A rack of heavy machinery collapsing: a big electrical short with a loud bang, sheet metal buckling, and a dense crackle of arcing electricity dying out."),
        ("ult_strings", "维度震荡", 4.4, "",
         "The longest bass strings of a concert grand piano rubbed with a steel bar: a huge slow beating drone, two nearly identical low notes pulsing against each other, wood and iron frame humming."),
        ("ult_strings_boom", "弦断", 2.6, "",
         "A massive steel suspension cable snapping under load: one savage crack, a deep whipping thud, and the whole structure ringing and shuddering as it dies away."),
    ]),
    ("第三组：Boss", "`boss_death` 目前是你选过的真实录音，不满意再做。", [
        ("boss_alarm", "Boss 登场", 3.0, "",
         "A huge ship's horn blast in thick fog, deep and rough, with the steel hull vibrating, followed by two short blasts of an old factory air-raid siren."),
        ("boss_enrage", "Boss 狂暴", 2.2, "",
         "A vast iron furnace door slamming open and a deep roar of fire surging out through a steel chamber, the metal groaning under the heat."),
        ("boss_windup", "Boss 技能蓄力", 1.4, "",
         "A large capacitor bank charging: a rising electric whine building with a thick transformer hum, ending at its tightest point just before release."),
        ("boss_broken", "Boss 技能被打断", 0.8, "",
         "A thick glass tube breaking with a sharp crack, an electrical contactor dropping out with a clunk, and a machine powering down fast."),
        ("boss_meteor_rain", "Boss 流星雨", 2.0, "",
         "Five burning boulders tearing through the air one after another, each a deep rushing roar that ends in a heavy ground impact and scattered rock, the last ones further away."),
        ("boss_tidal_shield", "Boss 潮汐护盾", 1.5, "",
         "A huge wave rising and holding: deep water swelling with a low transformer hum humming through it, ending with a heavy wet slap against a sea wall."),
        ("boss_summon", "Boss 召唤", 1.6, "",
         "Air being sucked hard through a large steel vent, then a heavy hatch dropping open with a deep thud and something large settling inside the chamber."),
        ("boss_siege_beam", "Boss 攻城光束", 2.0, "",
         "A large plasma cutting torch ignited at full power: a violent roar of burning gas holding steady and thick, with a low electric hum shaking the workshop."),
        ("boss_corona", "Boss 日冕爆发", 2.0, "",
         "A wall of fire erupting from a burst gas main: a deep roaring whoosh of flame rising and rolling over the microphone, crackling as it burns out."),
        ("boss_devour", "Boss 吞噬", 2.2, "",
         "Everything being dragged into a giant drain: a long violent rush of air and water pulling inward, rising in pressure, ending in one very deep muffled thud and silence."),
        ("boss_magnetic_field", "Boss 磁场", 1.7, "",
         "A large Tesla coil running: a harsh buzzing crackle of electric arcs, fast pulsing mains hum, loose metal parts rattling against each other."),
        ("boss_escort", "Boss 放出护卫", 0.5, "",
         "A small drone launched from a catapult rail: a quick metallic clack and a short rushing whoosh pulling away."),
        ("boss_tick", "Boss 倒计时", 0.5, "每秒一声，要极干净。",
         "One tick of a heavy mechanical clock escapement, dry and precise, recorded very close."),
    ]),
    ("第四组：主武器", "每章一把。`fire` 是开火，`hit` 是命中。`w0` 最快每 0.11 秒响一次，不要有长尾巴。", [
        ("w0_fire", "第 1 章导弹开火", 0.5, "",
         "A small rocket launched from a tube: a sharp ignition click, a short thump of launch thrust and a quick hiss of exhaust. Close, dry, real."),
        ("w0_hit", "导弹命中", 0.5, "",
         "A small explosive charge going off: a solid low thump and a short burst of debris, stopping quickly."),
        ("w1_fire", "第 2 章动能棒开火", 0.7, "",
         "A massive tungsten rod fired by a naval railgun: a huge electric crack, a deep thump and the air tearing open behind it."),
        ("w1_hit", "动能棒命中", 1.0, "",
         "A heavy meteorite hitting bedrock: a very deep impact, rock shattering and a short rumble through the ground."),
        ("w2_fire", "第 3 章日冕斩开火", 0.5, "",
         "A long steel blade swung hard through the air: a quick rising swish ending in a clean metallic ring."),
        ("w2_hit", "日冕斩命中", 0.5, "",
         "A red-hot blade pressed into wet metal: a short sharp sizzle with a few small sparks and a faint thud."),
        ("w3_fire", "第 4 章引力井开火", 0.8, "",
         "A very heavy iron weight dropped down a long steel shaft: a falling low rumble diving downward in pitch."),
        ("w3_hit", "引力井坍缩", 1.0, "",
         "A sealed steel tank imploding: air rushing inward for half a second, then one deep crushing metallic thud."),
        ("w4_fire", "第 5 章冰晶霰弹开火", 0.5, "",
         "A shotgun fired in deep cold with ice shards spraying out: one dry bang with a bright crackle of breaking ice."),
        ("w4_hit", "冰晶命中", 0.5, "",
         "A block of ice shattering on concrete: crisp breaking ice and a few glassy pieces skittering away."),
        ("w5_fire", "第 6 章光矛开火", 0.6, "",
         "An industrial arc welder striking hard: a thick electric buzz and burn with a low hum beneath, clean and sustained, no high whine."),
        ("w5_hit", "光矛灼烧", 0.5, "",
         "A hot cutting torch touching steel plate: a short searing hiss with a small electric snap."),
        ("w6_fire", "第 7 章脉冲灯塔开火", 0.5, "四拍连发，四个变体音高递进。音色要短，开头就响。",
         "One dry tap on a metal radio telegraph key with a short clear tone, very short, starting instantly."),
        ("w6_hit", "脉冲命中", 0.5, "",
         "A single small static electric spark snapping, very short, starting instantly."),
        ("w7_fire", "第 8 章相对论喷流开火", 0.8, "",
         "A jet engine afterburner lit at full power: a violent ragged roar of burning gas with a deep pressure under it, ending abruptly."),
        ("w7_hit", "喷流命中", 0.6, "",
         "A pressurised gas cylinder bursting: a hard low bang and a fast blast of hot air."),
        ("w8_fire", "第 9 章宇宙网开火", 0.6, "",
         "Electric arcs jumping quickly across a steel lattice: a crackle with three fast snaps moving from point to point."),
        ("w8_hit", "宇宙网命中", 0.5, "",
         "A short electrical arc crackle on metal with a small low knock."),
        ("w9_fire", "第 10 章驻波开火", 0.9, "",
         "Two very long steel cables plucked together, nearly the same low note, beating slowly against each other with a deep shudder through the anchor."),
        ("w9_hit", "驻波命中", 0.6, "",
         "A heavy steel beam struck once and shaking: a metallic resonant clang with a fast wobble in the ring."),
    ]),
    ("第五组：天体武器", "", [
        ("body_beam", "光束", 0.5, "", "A short electric arc from a welding rod, a quick falling buzz with a small low knock."),
        ("body_chain", "连锁闪电", 0.5, "", "A static discharge jumping four times along a metal rail: four quick snapping sparks in a row, each slightly lower."),
        ("body_cluster", "集束弹", 0.5, "", "A firecracker string: one main bang and four small pops right after it."),
        ("body_gravity", "引力井", 0.7, "", "A heavy steel weight falling into a deep well, a low rush sinking downward in pitch."),
        ("body_meteor", "流星雨", 0.7, "", "A burning rock whooshing past overhead, followed by two heavy impacts on the ground."),
        ("body_prism", "棱镜折射", 0.5, "", "A sharp tap on a thick glass prism, then three small bright glass rings."),
        ("body_quake", "震荡", 0.7, "", "A ground tremor: a deep low rumble and heavy rocks knocking together."),
        ("body_rail", "磁轨贯穿", 0.5, "", "A coilgun firing: a dry electric snap, a thump and a short crack of air."),
        ("body_ring", "冲击环", 0.5, "", "A blast wave passing: a low thump and a quick spreading rush of air."),
        ("body_shell", "重炮弹", 0.5, "很频繁，比主武器轻。", "A small artillery shell bursting at a distance: a short solid thump and a brief crack of debris."),
        ("body_swarm", "微型导弹群", 0.5, "", "Four tiny rockets fired in a very fast burst, four quick hisses with a small low thump."),
        ("body_wave", "波阵面", 0.5, "", "A wide push of air through a long tunnel with a low wobbling pressure."),
    ]),
    ("第六组：命中与击毁", "这组响得最频繁。生成器最短 0.5 秒，生成时要求声音从第一帧开始，我再裁短。", [
        ("turret", "炮塔开火", 0.5, "目标约 0.06 秒，只要最开头那一下。", "One very short dry shot from a small autocannon, a single tight crack, starting instantly, no echo."),
        ("hit_rock", "打中岩石", 0.5, "", "A small hard pebble striking stone, one short dry knock, starting instantly."),
        ("hit_ship", "打中舰船", 0.5, "", "A bolt striking a steel hull plate, one short dull metallic tick, starting instantly."),
        ("hit_energy", "打中能量体", 0.5, "", "One tiny hiss of a drop of water on a hot pan, starting instantly."),
        ("hit_exotic", "打中奇异物质", 0.5, "", "One small glass tap with a tiny warble as it rings, starting instantly."),
        ("kill", "普通目标击毁", 0.5, "", "A small compact explosion: a low thump and a short burst, stopping fast."),
        ("kill_big", "大目标击毁", 1.0, "", "A car-sized explosion with glass and metal debris falling after it. Real outdoor recording."),
        ("kill_metal", "金属目标击毁", 0.5, "", "A metal drum bursting: a low thump with sheet metal shards clattering."),
        ("kill_energy", "能量目标击毁", 0.5, "", "A gas flare igniting and dying: a low thump and a soft rush of burning air."),
        ("kill_exotic", "奇异目标击毁", 0.6, "", "A sealed glass vessel collapsing inward with a sharp suck of air and a dull thud."),
        ("shield_break", "护盾破碎", 0.5, "", "A thick pane of glass breaking with a heavy crack, the pieces falling, a small low thud."),
        ("enemy_split", "分裂者裂开", 0.5, "", "A rock splitting in two with a sharp crack and two small thuds."),
        ("minion_launch", "母舰放出小敌人", 0.5, "", "A small hatch popping open and a quick rushing launch."),
        ("deflect", "子弹被弹开", 0.5, "", "A bullet ricochet off steel, a short rising whine with a scrape of metal."),
    ]),
    ("第七组：新机关（游戏里还在借用旧音效）", "这组是这两天新加的，生成后我再接进去。", [
        ("hammer_blow", "打楔大锤砸下", 1.2, "", "A huge forging hammer dropping onto a steel wedge: one enormous dead-weight clang with a deep thud, the anvil ringing briefly. Real forge recording, close."),
        ("cable_strand", "钢缆断一股", 0.5, "", "One strand of a thick steel wire rope snapping under a blade: a sharp short metallic ping with a small creak."),
        ("cable_snap", "钢缆崩断", 1.2, "", "A thick steel cable parting under huge tension: one savage crack and a fast metallic whip through the air, the ends lashing and clattering on steel."),
        ("blade_drop", "铡刀落到底", 0.9, "", "A heavy steel guillotine blade slamming shut against its bed: a deep sliding scrape cut off by one solid metal crunch."),
        ("wrench_crack", "扭力扳手到位", 0.5, "", "A big torque wrench reaching its setting: one loud sharp mechanical crack of the click mechanism."),
        ("wrench_ratchet", "棘轮回程", 0.5, "", "A large steel socket wrench ratchet swung back, a quick dry rattle of three clicks."),
        ("pin_ring", "定位销顶到轮缘", 0.5, "", "A steel pin hitting the rim of a spinning iron flywheel, a bright hard clang with a short scrape."),
        ("pin_home", "定位销推到底", 0.7, "", "A heavy steel locating pin sliding into a machined hole and bottoming out with a deep precise clunk."),
        ("detent", "飞轮过正时点", 0.5, "", "A small spring-loaded ball dropping into a detent on a heavy flywheel, one soft precise tick."),
        ("lid_throw", "保险盖弹开", 0.7, "", "A spring-loaded steel safety cover snapping open and hitting its stop with a hard clack."),
        ("lid_slam", "保险盖摔回", 0.6, "", "A spring-loaded steel safety cover slamming shut, a sharp heavy metal slap."),
        ("red_button", "红钮按到底", 2.0, "", "A big industrial start button pressed home: a solid mechanical clunk, a huge contactor pulling in, and a whole factory of machinery starting to surge up."),
        ("button_press", "重型按钮压入", 0.7, "", "A heavy industrial push button being pressed in against a stiff spring and locking with a deep latch clunk."),
    ]),
    ("第八组：结局", "", [
        ("ending_bang", "结局爆发一", 7.0, "", "The Trinity bomb test as heard far across open desert: a shattering crack, then a long deep rolling thunder echoing back and forth off distant mountains."),
        ("ending_bang2", "结局爆发二", 8.0, "", "An enormous explosion rolling over a whole valley, very deep and slow, thunder echoing for many seconds and fading into wind."),
        ("ending_crunch", "结局碾碎", 6.2, "", "A giant steel structure being slowly crushed: deep groaning metal, rivets popping, plates buckling and finally folding with a heavy crunch."),
        ("ending_whoosh", "结局掠过", 2.4, "", "Something enormous passing very fast overhead: a deep rushing roar of air that swells and tears away."),
        ("ending_shatter", "结局碎裂", 2.6, "", "A huge glass ceiling falling and shattering on stone, thousands of pieces scattering in a big hall."),
        ("ending_meteor", "结局流星", 4.6, "", "A burning meteor tearing across the sky: a long rushing roar with crackling, passing over and fading far away."),
        ("ending_firework_up", "烟花升空", 0.8, "", "A single firework shell launched from a mortar: a thump and a rising whistle."),
        ("ending_firework", "烟花绽放", 2.0, "", "A large firework shell bursting high overhead: a deep boom echoing off buildings, then a shower of crackling sparks."),
    ]),
    ("第九组：结算与界面（这组大多是你以前选过的，不想换可以跳过）", "", [
        ("coin", "金币入账", 0.5, "连续到账时游戏会升高音高。", "One small brass coin dropping into a metal tray, a clean bright clink."),
        ("purchase", "购买", 0.5, "", "A brass cash register key pressed, a short solid mechanical ding."),
        ("upgrade", "部署新武器", 1.0, "", "A heavy steel breech closing and locking in three quick mechanical stages, ending in a clear ring."),
        ("upgrade_damage", "升级·伤害/炮塔", 0.5, "同一类声音，稳重精确。", "A heavy machined steel part seating into place, one solid precise thunk."),
        ("upgrade_turrets", "升级·炮塔", 0.5, "", "A mechanical assembly clicking together, two quick solid steel clicks."),
        ("upgrade_reload", "升级·装填", 0.5, "", "A rifle round seating into the chamber, one dry sharp metal snap."),
        ("upgrade_pierce", "升级·穿透", 0.5, "", "A steel punch going through thin plate, one very sharp snap."),
        ("upgrade_crit", "升级·暴击", 0.6, "", "A small brass bell tapped once by a mechanism, bright and clean."),
        ("upgrade_core", "升级·核心", 0.7, "", "A heavy mechanism locking in with a deep clunk, then a small brass bell ringing out."),
        ("milestone", "里程碑", 0.8, "", "A big brass ship's bell struck once, a deep clear ring with a heavy latch dropping under it."),
        ("wave_clear", "一波打完", 0.8, "", "A heavy steel gate settling shut with a clean clunk and a short ring."),
        ("victory", "全部通关", 4.0, "", "Great cathedral bells ringing out together over a distant crowd, slowly fading in a big open square."),
        ("failed", "防线失守", 2.6, "", "A whole power station shutting down: heavy breakers dropping out one by one and a huge generator winding down to silence."),
        ("jump", "尺度跃迁", 7.0, "现在是你选过的真实录音。", "A huge steam turbine spooling from silence up to full speed over six seconds, the air roaring and rising, ending in one deep hit."),
        ("boss_death", "Boss 爆炸", 5.0, "现在是你选过的真实录音。", "A huge fuel depot exploding: one violent crack, a towering fireball roar and steel structures collapsing with debris raining down. Real outdoor recording."),
        ("ui_click", "按钮点击", 0.5, "", "A small heavy toggle switch flicked once, a short dry click."),
        ("ui_open", "打开面板", 0.5, "", "A steel drawer on heavy runners sliding open and stopping with a soft clunk."),
        ("ui_close", "关闭面板", 0.5, "", "A steel drawer on heavy runners sliding shut with a soft clunk."),
        ("ui_deny", "不可用", 0.5, "", "A locked steel handle rattling once against its stop, a dull double clack."),
    ]),
]


def lever_doc():
    # The takes still owed from the lever list, so this file is the only one to work from.
    text = open(os.path.join(ROOT, "docs", "SFX_AI_PROMPTS_LEVER.md"), encoding="utf-8").read()
    found = []
    for key in LEVER_DOC:
        block = re.search(r"### \d+\. ([^\n]+?) · `%s` · ([\d.]+) 秒 · 需要 \d 个[^`]*```\n(.+?)\n```" % key, text, re.S)
        found.append((key, block.group(1), float(block.group(2)), "", block.group(3)))
    return found


def main():
    manifest = json.load(open(os.path.join(ROOT, "assets", "audio", "sfx", "sfx_manifest.json"), encoding="utf-8"))
    groups = list(GROUPS)
    body = [(key, BODY_NAMES[key], max(.5, seconds), "", prompt) for key, (seconds, prompt) in BODY_PROMPTS.items()]
    groups[4] = (groups[4][0], groups[4][1], groups[4][2] + body)
    groups[6] = (groups[6][0], groups[6][1], lever_doc() + groups[6][2])
    lines = [
        "# 天穹防线全部音效 · AI 生成提示词", "",
        "给 AI 音效生成器用（例如 ElevenLabs Sound Effects）。把代码块里的英文整段贴进去，时长按标题填，每条生成 3–4 个，挑最好的。", "",
        "生成后告诉我每条对应哪个编号，或按「编号_序号」命名（例如 `kill_0.wav`），放进 `G:/audio_library/ai_sfx/`，也可以直接发给我。裁剪、响度对齐和装进游戏由 Claude 来做。", "",
        "上 Steam 前要确认生成器的商用授权，免费账号通常不能商用。", "",
        "挑选标准：要像真实录音，不要合成器音色，不要电影预告片式的“咚”，开头要干脆，不能有空白。提示词里故意没写 cinematic、trailer、sci-fi，这几个词最容易生成出 AI 味。", "",
        "生成器最短通常是 0.5 秒，标题里的时长已按这个下限写。比 0.5 秒更短的音效由我裁短。“需要 N 个”是游戏里的变体数，每个变体分开生成才不会听出重复。", "",
    ]
    number = 0
    written = set()
    for title, note, items in groups:
        lines += ["## " + title, ""]
        if note:
            lines += [note, ""]
        for key, name, seconds, tip, prompt in items:
            number += 1
            written.add(key)
            count = manifest.get(key, NEW_COUNT.get(key, 1))
            lines += ["### %d. %s · `%s` · %s 秒 · 需要 %d 个" % (number, name, key, ("%.1f" % seconds), count), ""]
            if tip:
                lines += [tip, ""]
            ending = "" if "No music" in prompt or "no music" in prompt else END
            lines += ["```", prompt + ending, "```", ""]
    missing = [key for key in manifest if key not in written and key not in DONE]
    if missing:
        raise SystemExit("no prompt for: %s" % missing)
    open(OUT, "w", encoding="utf-8", newline="\n").write("\n".join(lines))
    print("%d prompts, %d variants" % (number, sum(manifest.get(k, 1) for k in written)))


main()
