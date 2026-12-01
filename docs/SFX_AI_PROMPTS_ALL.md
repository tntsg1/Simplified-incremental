# 天穹防线全部音效 · AI 生成提示词

给 AI 音效生成器用（例如 ElevenLabs Sound Effects）。把代码块里的英文整段贴进去，时长按标题填，每条生成 3–4 个，挑最好的。

生成后告诉我每条对应哪个编号，或按「编号_序号」命名（例如 `kill_0.wav`），放进 `G:/audio_library/ai_sfx/`，也可以直接发给我。裁剪、响度对齐和装进游戏由 Claude 来做。

上 Steam 前要确认生成器的商用授权，免费账号通常不能商用。

挑选标准：要像真实录音，不要合成器音色，不要电影预告片式的“咚”，开头要干脆，不能有空白。提示词里故意没写 cinematic、trailer、sci-fi，这几个词最容易生成出 AI 味。

生成器最短通常是 0.5 秒，标题里的时长已按这个下限写。比 0.5 秒更短的音效由我裁短。“需要 N 个”是游戏里的变体数，每个变体分开生成才不会听出重复。

## 第一组：核弹（优先）

### 1. 核弹起爆 · `ult_nuke_boom` · 5.0 秒 · 需要 1 个

全游戏最大的一声。真实核爆听感是一声撕裂后长长的滚雷，不是电影里的“咚”。

```
Real field recording of an enormous bomb detonation heard from several kilometres away across open desert: one violent crack of the shock front hitting the microphone, then deep slow rolling thunder that tumbles and recedes across the landscape, with dust and small debris pattering down at the end. Natural outdoor air, real low end, slight wind distortion on the microphone. No music, no voices.
```

### 2. 核弹发射与飞行 · `ult_nuke` · 1.5 秒 · 需要 1 个

起爆时会被切断。

```
A heavy ballistic rocket igniting and climbing away: a sharp ignition crack, a violent ragged rocket roar pulling quickly upward and thinning into a distant whistle, then the air going almost silent. Real outdoor rocket launch recording. No music, no voices.
```

## 第二组：其他大招

### 3. 光粒显形与逼近 · `ult_photoid` · 2.2 秒 · 需要 1 个

孤零零一颗粒子飞来，越近越紧。

```
A wet finger circling the rim of a crystal glass, one thin pure ringing tone slowly rising in pitch and pressure, with faint high air hiss building behind it. Very sparse and lonely, close microphone. No music, no voices.
```

### 4. 光粒命中 · `ult_photoid_boom` · 2.2 秒 · 需要 1 个

```
A steel plate struck by a supersonic slug: one blinding sharp metallic crack, a deep ground-shaking thud under it, and a long clean bell-like ring fading away. Real impact recording. No music, no voices.
```

### 5. 水滴贯穿 · `ult_droplet_boom` · 0.5 秒 · 需要 1 个

```
An extremely fast projectile passing the microphone: a razor-thin supersonic whip crack with a short tearing of air and a hard thud at the very end. Real ballistic recording, dry. No music, no voices.
```

### 6. 水滴抵达定格 · `drop_arrive` · 1.5 秒 · 需要 1 个

```
A heavy glass sphere slamming into a steel anvil: a hard sharp crack, a deep thud felt in the chest, glass fragments falling, and one thin high ring left hanging in the air. No music, no voices.
```

### 7. 水滴贯穿后目标碎裂 · `drop_shatter` · 0.5 秒 · 需要 4 个

极频繁，要短且清脆。

```
A single small crystal shattering on stone: one crisp glassy break with a tiny low knock under it, very short, no tail. No music, no voices.
```

### 8. 一向箔展开 · `ult_foil` · 2.0 秒 · 需要 1 个

安静、庄重，声音像被慢慢抽走。

```
A huge sheet of thin metal foil being slowly unrolled in a cathedral: faint shimmering metal rustle, a very low organ pipe swelling underneath, air slowly being drawn out of the room. No music, no voices.
```

### 9. 一向箔降维 · `ult_foil_boom` · 3.0 秒 · 需要 1 个

```
A giant cathedral organ pipe sounding one enormous low note as a vast sheet of steel collapses flat with a single deep boom, the air pressed out in one long exhale, and the stone room ringing afterwards. No music, no voices.
```

### 10. 目标被压平 · `foil_flatten` · 0.5 秒 · 需要 4 个

四个变体，音高依次升高，连起来像一串钟。

```
A single small tubular bell struck once with a soft mallet: clean, bright and short, natural decay, recorded close. No music, no voices.
```

### 11. 傅里叶采样 · `ult_fourier` · 1.2 秒 · 需要 1 个

```
Two slow strikes on a large bronze temple bell, quiet and solemn, with the hum of the bell lingering in a stone hall. No music, no voices.
```

### 12. 笔尖扫过目标 · `fourier_note` · 0.6 秒 · 需要 1 个

游戏里会逐个升高音高，这里只要一个单音。

```
One note on a wooden and metal glockenspiel struck with a soft mallet, pure and warm, short natural decay, dry recording. No music, no voices.
```

### 13. 傅里叶画完 · `ult_fourier_boom` · 3.0 秒 · 需要 1 个

```
A large peal of bronze cathedral bells ringing together in one great swell, with long stone-hall reverberation slowly dying away. Real bell tower recording. No music, no voices.
```

### 14. 质数启动 · `ult_prime` · 0.6 秒 · 需要 1 个

```
A five-stroke roll on a large war drum, each hit heavier than the last, leather and wood, close in a big room. No music, no voices.
```

### 15. 质数每拍 · `prime_beat` · 0.9 秒 · 需要 1 个

游戏里逐拍升高音高。

```
One huge timpani stroke with a soft metal bell tapped on top, deep and round, natural decay in a concert hall. No music, no voices.
```

### 16. 质数终拍 · `prime_finale` · 3.0 秒 · 需要 1 个

```
A massive final hit on every drum of a taiko ensemble at once with cathedral bells ringing out over it and the hall roaring with the decay. No music, no voices.
```

### 17. 曼德博分形展开 · `ult_mandelbrot` · 3.5 秒 · 需要 1 个

```
Dozens of tuning forks being struck one after another and left ringing, overlapping into a thick slowly widening shimmer of metal, recorded in a tiled room. No music, no voices.
```

### 18. 分形吞没全场 · `ult_mandelbrot_boom` · 2.2 秒 · 需要 1 个

```
A deep gong struck very hard in a large hall, the note swelling and bending downward as a rush of air falls away beneath it. No music, no voices.
```

### 19. 降低光速 · `ult_lightspeed` · 6.0 秒 · 需要 1 个

时间凝滞，整段慢慢压低。

```
A heavy industrial flywheel slowly coasting down in an empty concrete hall, its deep hum sinking lower and lower, every small sound stretched and thick as if heard underwater. No music, no voices.
```

### 20. 光速恢复 · `ult_lightspeed_boom` · 3.0 秒 · 需要 1 个

```
A huge turbine spooling back up from silence in two seconds with a rising roar of air, ending in one hard rush that blows past the microphone. No music, no voices.
```

### 21. 改写 π · `ult_pi` · 2.0 秒 · 需要 1 个

现实卡顿，像机器出了错。

```
An old mechanical calculator jamming: gears stuttering, relays chattering unevenly, a tape recorder dragging and warping in pitch, metal parts catching and slipping. No music, no voices.
```

### 22. 几何崩塌 · `ult_pi_boom` · 2.6 秒 · 需要 1 个

```
A rack of heavy machinery collapsing: a big electrical short with a loud bang, sheet metal buckling, and a dense crackle of arcing electricity dying out. No music, no voices.
```

### 23. 维度震荡 · `ult_strings` · 4.4 秒 · 需要 1 个

```
The longest bass strings of a concert grand piano rubbed with a steel bar: a huge slow beating drone, two nearly identical low notes pulsing against each other, wood and iron frame humming. No music, no voices.
```

### 24. 弦断 · `ult_strings_boom` · 2.6 秒 · 需要 1 个

```
A massive steel suspension cable snapping under load: one savage crack, a deep whipping thud, and the whole structure ringing and shuddering as it dies away. No music, no voices.
```

## 第三组：Boss

`boss_death` 目前是你选过的真实录音，不满意再做。

### 25. Boss 登场 · `boss_alarm` · 3.0 秒 · 需要 1 个

```
A huge ship's horn blast in thick fog, deep and rough, with the steel hull vibrating, followed by two short blasts of an old factory air-raid siren. No music, no voices.
```

### 26. Boss 狂暴 · `boss_enrage` · 2.2 秒 · 需要 1 个

```
A vast iron furnace door slamming open and a deep roar of fire surging out through a steel chamber, the metal groaning under the heat. No music, no voices.
```

### 27. Boss 技能蓄力 · `boss_windup` · 1.4 秒 · 需要 1 个

```
A large capacitor bank charging: a rising electric whine building with a thick transformer hum, ending at its tightest point just before release. No music, no voices.
```

### 28. Boss 技能被打断 · `boss_broken` · 0.8 秒 · 需要 1 个

```
A thick glass tube breaking with a sharp crack, an electrical contactor dropping out with a clunk, and a machine powering down fast. No music, no voices.
```

### 29. Boss 流星雨 · `boss_meteor_rain` · 2.0 秒 · 需要 1 个

```
Five burning boulders tearing through the air one after another, each a deep rushing roar that ends in a heavy ground impact and scattered rock, the last ones further away. No music, no voices.
```

### 30. Boss 潮汐护盾 · `boss_tidal_shield` · 1.5 秒 · 需要 1 个

```
A huge wave rising and holding: deep water swelling with a low transformer hum humming through it, ending with a heavy wet slap against a sea wall. No music, no voices.
```

### 31. Boss 召唤 · `boss_summon` · 1.6 秒 · 需要 1 个

```
Air being sucked hard through a large steel vent, then a heavy hatch dropping open with a deep thud and something large settling inside the chamber. No music, no voices.
```

### 32. Boss 攻城光束 · `boss_siege_beam` · 2.0 秒 · 需要 1 个

```
A large plasma cutting torch ignited at full power: a violent roar of burning gas holding steady and thick, with a low electric hum shaking the workshop. No music, no voices.
```

### 33. Boss 日冕爆发 · `boss_corona` · 2.0 秒 · 需要 1 个

```
A wall of fire erupting from a burst gas main: a deep roaring whoosh of flame rising and rolling over the microphone, crackling as it burns out. No music, no voices.
```

### 34. Boss 吞噬 · `boss_devour` · 2.2 秒 · 需要 1 个

```
Everything being dragged into a giant drain: a long violent rush of air and water pulling inward, rising in pressure, ending in one very deep muffled thud and silence. No music, no voices.
```

### 35. Boss 磁场 · `boss_magnetic_field` · 1.7 秒 · 需要 1 个

```
A large Tesla coil running: a harsh buzzing crackle of electric arcs, fast pulsing mains hum, loose metal parts rattling against each other. No music, no voices.
```

### 36. Boss 放出护卫 · `boss_escort` · 0.5 秒 · 需要 2 个

```
A small drone launched from a catapult rail: a quick metallic clack and a short rushing whoosh pulling away. No music, no voices.
```

### 37. Boss 倒计时 · `boss_tick` · 0.5 秒 · 需要 3 个

每秒一声，要极干净。

```
One tick of a heavy mechanical clock escapement, dry and precise, recorded very close. No music, no voices.
```

## 第四组：主武器

每章一把。`fire` 是开火，`hit` 是命中。`w0` 最快每 0.11 秒响一次，不要有长尾巴。

### 38. 第 1 章导弹开火 · `w0_fire` · 0.5 秒 · 需要 3 个

```
A small rocket launched from a tube: a sharp ignition click, a short thump of launch thrust and a quick hiss of exhaust. Close, dry, real. No music, no voices.
```

### 39. 导弹命中 · `w0_hit` · 0.5 秒 · 需要 3 个

```
A small explosive charge going off: a solid low thump and a short burst of debris, stopping quickly. No music, no voices.
```

### 40. 第 2 章动能棒开火 · `w1_fire` · 0.7 秒 · 需要 3 个

```
A massive tungsten rod fired by a naval railgun: a huge electric crack, a deep thump and the air tearing open behind it. No music, no voices.
```

### 41. 动能棒命中 · `w1_hit` · 1.0 秒 · 需要 3 个

```
A heavy meteorite hitting bedrock: a very deep impact, rock shattering and a short rumble through the ground. No music, no voices.
```

### 42. 第 3 章日冕斩开火 · `w2_fire` · 0.5 秒 · 需要 3 个

```
A long steel blade swung hard through the air: a quick rising swish ending in a clean metallic ring. No music, no voices.
```

### 43. 日冕斩命中 · `w2_hit` · 0.5 秒 · 需要 3 个

```
A red-hot blade pressed into wet metal: a short sharp sizzle with a few small sparks and a faint thud. No music, no voices.
```

### 44. 第 4 章引力井开火 · `w3_fire` · 0.8 秒 · 需要 3 个

```
A very heavy iron weight dropped down a long steel shaft: a falling low rumble diving downward in pitch. No music, no voices.
```

### 45. 引力井坍缩 · `w3_hit` · 1.0 秒 · 需要 3 个

```
A sealed steel tank imploding: air rushing inward for half a second, then one deep crushing metallic thud. No music, no voices.
```

### 46. 第 5 章冰晶霰弹开火 · `w4_fire` · 0.5 秒 · 需要 3 个

```
A shotgun fired in deep cold with ice shards spraying out: one dry bang with a bright crackle of breaking ice. No music, no voices.
```

### 47. 冰晶命中 · `w4_hit` · 0.5 秒 · 需要 3 个

```
A block of ice shattering on concrete: crisp breaking ice and a few glassy pieces skittering away. No music, no voices.
```

### 48. 第 6 章光矛开火 · `w5_fire` · 0.6 秒 · 需要 3 个

```
An industrial arc welder striking hard: a thick electric buzz and burn with a low hum beneath, clean and sustained, no high whine. No music, no voices.
```

### 49. 光矛灼烧 · `w5_hit` · 0.5 秒 · 需要 3 个

```
A hot cutting torch touching steel plate: a short searing hiss with a small electric snap. No music, no voices.
```

### 50. 第 7 章脉冲灯塔开火 · `w6_fire` · 0.5 秒 · 需要 4 个

四拍连发，四个变体音高递进。音色要短，开头就响。

```
One dry tap on a metal radio telegraph key with a short clear tone, very short, starting instantly. No music, no voices.
```

### 51. 脉冲命中 · `w6_hit` · 0.5 秒 · 需要 3 个

```
A single small static electric spark snapping, very short, starting instantly. No music, no voices.
```

### 52. 第 8 章相对论喷流开火 · `w7_fire` · 0.8 秒 · 需要 3 个

```
A jet engine afterburner lit at full power: a violent ragged roar of burning gas with a deep pressure under it, ending abruptly. No music, no voices.
```

### 53. 喷流命中 · `w7_hit` · 0.6 秒 · 需要 3 个

```
A pressurised gas cylinder bursting: a hard low bang and a fast blast of hot air. No music, no voices.
```

### 54. 第 9 章宇宙网开火 · `w8_fire` · 0.6 秒 · 需要 3 个

```
Electric arcs jumping quickly across a steel lattice: a crackle with three fast snaps moving from point to point. No music, no voices.
```

### 55. 宇宙网命中 · `w8_hit` · 0.5 秒 · 需要 3 个

```
A short electrical arc crackle on metal with a small low knock. No music, no voices.
```

### 56. 第 10 章驻波开火 · `w9_fire` · 0.9 秒 · 需要 3 个

```
Two very long steel cables plucked together, nearly the same low note, beating slowly against each other with a deep shudder through the anchor. No music, no voices.
```

### 57. 驻波命中 · `w9_hit` · 0.6 秒 · 需要 3 个

```
A heavy steel beam struck once and shaking: a metallic resonant clang with a fast wobble in the ring. No music, no voices.
```

## 第五组：天体武器

### 58. 光束 · `body_beam` · 0.5 秒 · 需要 3 个

```
A short electric arc from a welding rod, a quick falling buzz with a small low knock. No music, no voices.
```

### 59. 连锁闪电 · `body_chain` · 0.5 秒 · 需要 3 个

```
A static discharge jumping four times along a metal rail: four quick snapping sparks in a row, each slightly lower. No music, no voices.
```

### 60. 集束弹 · `body_cluster` · 0.5 秒 · 需要 2 个

```
A firecracker string: one main bang and four small pops right after it. No music, no voices.
```

### 61. 引力井 · `body_gravity` · 0.7 秒 · 需要 2 个

```
A heavy steel weight falling into a deep well, a low rush sinking downward in pitch. No music, no voices.
```

### 62. 流星雨 · `body_meteor` · 0.7 秒 · 需要 2 个

```
A burning rock whooshing past overhead, followed by two heavy impacts on the ground. No music, no voices.
```

### 63. 棱镜折射 · `body_prism` · 0.5 秒 · 需要 2 个

```
A sharp tap on a thick glass prism, then three small bright glass rings. No music, no voices.
```

### 64. 震荡 · `body_quake` · 0.7 秒 · 需要 2 个

```
A ground tremor: a deep low rumble and heavy rocks knocking together. No music, no voices.
```

### 65. 磁轨贯穿 · `body_rail` · 0.5 秒 · 需要 3 个

```
A coilgun firing: a dry electric snap, a thump and a short crack of air. No music, no voices.
```

### 66. 冲击环 · `body_ring` · 0.5 秒 · 需要 2 个

```
A blast wave passing: a low thump and a quick spreading rush of air. No music, no voices.
```

### 67. 重炮弹 · `body_shell` · 0.5 秒 · 需要 3 个

很频繁，比主武器轻。

```
A small artillery shell bursting at a distance: a short solid thump and a brief crack of debris. No music, no voices.
```

### 68. 微型导弹群 · `body_swarm` · 0.5 秒 · 需要 2 个

```
Four tiny rockets fired in a very fast burst, four quick hisses with a small low thump. No music, no voices.
```

### 69. 波阵面 · `body_wave` · 0.5 秒 · 需要 2 个

```
A wide push of air through a long tunnel with a low wobbling pressure. No music, no voices.
```

### 70. 塔顶导弹齐射 · `body_salvo` · 0.8 秒 · 需要 2 个

```
Four small rockets launching in quick succession from a rooftop launcher. Each has a sharp hatch pop and a short ignition hiss, about 80 ms apart, followed by a rising whoosh as they climb away. Close, dry, realistic, no music.
```

### 71. 潮汐隆起 · `body_tide` · 1.0 秒 · 需要 2 个

```
A deep ocean surge being pulled backward: heavy water swelling and then draining away, like a huge wave sucked back off a shore, with a low rumbling undertow. Realistic, no voices, no music.
```

### 72. 凯斯勒碎片云 · `body_kessler` · 0.9 秒 · 需要 2 个

```
A cloud of sharp metal debris spinning fast in a circle: dense rattling metal shards and small clinks whirling around the listener, gritty and metallic. Realistic, no music.
```

### 73. 感应尖刺 · `body_induction` · 0.9 秒 · 需要 2 个

```
A heavy metal spike falling from the sky with a short descending whistle, slamming into the ground with a hard metallic thud, followed by a crackling electrical surge and a brief buzz as nearby machines short out. Realistic, no music.
```

### 74. 日珥抛射 · `body_flare` · 1.0 秒 · 需要 2 个

```
A huge burst of fire erupting and arcing away overhead: a deep roaring flame whoosh with crackling, powerful and hot, fading as it flies off. Realistic, no music.
```

### 75. 晶体侵蚀 · `body_crystal` · 0.7 秒 · 需要 2 个

```
Ice crystals rapidly growing over a metal surface: a sharp ice crack followed by quick crunchy creaking and tiny glassy ticks as the ice spreads. Cold, brittle, close-up, realistic. No music, no voices.
```

### 76. 晶体碎裂 · `body_crystal_burst` · 0.6 秒 · 需要 3 个

```
A cluster of ice crystals shattering: a bright, glassy ice burst with shards scattering outward, crisp and short, with a small natural room tail. Realistic. No music, no voices.
```

### 77. 大暗斑风暴 · `body_vortex` · 1.2 秒 · 需要 2 个

```
A violent storm gust swirling in a circle: howling wind rotating around the listener in stereo, with a low thunder-like rumble underneath. Dark, heavy, realistic, no music.
```

### 78. 冥卫双星流星锤 · `body_bola` · 0.8 秒 · 需要 2 个

```
Two heavy stone weights tied together, whirling through the air like a bola: a doubled swooshing rotation passing fast, ending in one heavy dull impact. Realistic, no music.
```

### 79. 金唱片回旋 · `body_record` · 1.0 秒 · 需要 2 个

```
A metal disc spinning through the air like a thrown boomerang: a whirring hum that flies away and comes back past the listener, with a faint bright metallic ring. Realistic, no music.
```

### 80. 引力放大镜 · `body_magnify` · 0.9 秒 · 需要 2 个

```
A large glass lens being brought into focus: a soft glass resonance like a wet finger on a wine glass rim, swelling and sharpening into one clear crystal ping. Delicate, clean, real glass, no music.
```

### 81. 三体乱舞 · `body_trisolar` · 1.3 秒 · 需要 2 个

```
Three large fireballs orbiting around each other: deep roaring flame whooshes circling the stereo field, overlapping and chaotic, ending with one fireball flung away into the distance. Realistic, no music.
```

### 82. 天狼猎犬 · `body_hound` · 0.8 秒 · 需要 2 个

```
A small, fast projectile leaping between targets: five quick sharp whip-like swishes in a row, each ending in a tiny solid hit, getting slightly faster. Snappy and physical, not electronic, no music.
```

### 83. 织女织网 · `body_loom` · 1.9 秒 · 需要 2 个

```
A large rope net thrown over an area and then yanked shut: a flurry of rope whips as it spreads, taut cords creaking and stretching, then one hard cinch as it is pulled tight. Realistic, no music.
```

### 84. 脉冲星脉冲串 · `body_pulsetrain` · 0.8 秒 · 需要 2 个

```
Eight short rhythmic clicks in strict tempo, about 70 ms apart, like a radio telescope recording of a pulsar: dry pulses with a faint radio static texture. No music, no melody.
```

### 85. 星系并合 · `body_infall` · 1.2 秒 · 需要 2 个

```
Many objects rushing in from every direction and colliding at the center: a reverse-swelling whoosh that builds for 0.7 seconds, then one deep heavy impact with scattering debris. Cinematic and powerful, no music.
```

### 86. 暗物质雷布设 · `body_darkmine` · 0.8 秒 · 需要 2 个

```
Something heavy placed quietly into deep water: a muffled, low underwater thump and a soft dark pulse, very subtle and ominous, almost inaudible. Realistic, no music.
```

### 87. 宇宙纤维墙 · `body_wall` · 1.0 秒 · 需要 2 个

```
A massive stone wall rising out of the ground: heavy grinding rock and rumbling earth, ending with a solid deep thud as it locks into place. Realistic, no music.
```

### 88. 吸积盘 · `body_quasar` · 1.0 秒 · 需要 2 个

```
A whirlpool of hot gas spinning up faster and faster: a rising, whirring roar like a jet turbine spooling up, mixed with swirling wind, building tension. Realistic, no music.
```

### 89. 类星体双极喷流 · `body_quasar_jet` · 0.7 秒 · 需要 2 个

```
Twin jets of fire blasting out in opposite directions: a violent rocket-engine burst with a deep boom, short and powerful. Realistic, no music.
```

### 90. 时间锚 · `body_chrono` · 1.3 秒 · 需要 2 个

```
A large mechanical clock winding down: loud clock ticks getting slower and slower, gears straining, the final tick stretched and heavy. Real clockwork, no music.
```

### 91. 时间回弹 · `body_chrono_snap` · 0.7 秒 · 需要 2 个

```
Time snapping back: a short reversed whoosh sucking inward, then a sharp, heavy clockwork snap and a fast spring-release ratchet. Realistic, no music.
```

### 92. 认知劫持 · `body_ghost` · 0.8 秒 · 需要 2 个

```
A machine's control system being hijacked: a short burst of radio static and a garbled, distorted transmission, then an engine forced into reverse with a grinding whine. No music.
```

### 93. 灰蛊传染 · `body_goo` · 1.0 秒 · 需要 2 个

```
Acid eating through metal: a fizzing, bubbling chemical sizzle with tiny crackles of corroding metal, wet and creepy. Realistic, no music.
```

## 第六组：命中与击毁

这组响得最频繁。生成器最短 0.5 秒，生成时要求声音从第一帧开始，我再裁短。

### 94. 炮塔开火 · `turret` · 0.5 秒 · 需要 4 个

目标约 0.06 秒，只要最开头那一下。

```
One very short dry shot from a small autocannon, a single tight crack, starting instantly, no echo. No music, no voices.
```

### 95. 打中岩石 · `hit_rock` · 0.5 秒 · 需要 4 个

```
A small hard pebble striking stone, one short dry knock, starting instantly. No music, no voices.
```

### 96. 打中舰船 · `hit_ship` · 0.5 秒 · 需要 4 个

```
A bolt striking a steel hull plate, one short dull metallic tick, starting instantly. No music, no voices.
```

### 97. 打中能量体 · `hit_energy` · 0.5 秒 · 需要 4 个

```
One tiny hiss of a drop of water on a hot pan, starting instantly. No music, no voices.
```

### 98. 打中奇异物质 · `hit_exotic` · 0.5 秒 · 需要 4 个

```
One small glass tap with a tiny warble as it rings, starting instantly. No music, no voices.
```

### 99. 普通目标击毁 · `kill` · 0.5 秒 · 需要 4 个

```
A small compact explosion: a low thump and a short burst, stopping fast. No music, no voices.
```

### 100. 大目标击毁 · `kill_big` · 1.0 秒 · 需要 3 个

```
A car-sized explosion with glass and metal debris falling after it. Real outdoor recording. No music, no voices.
```

### 101. 金属目标击毁 · `kill_metal` · 0.5 秒 · 需要 4 个

```
A metal drum bursting: a low thump with sheet metal shards clattering. No music, no voices.
```

### 102. 能量目标击毁 · `kill_energy` · 0.5 秒 · 需要 4 个

```
A gas flare igniting and dying: a low thump and a soft rush of burning air. No music, no voices.
```

### 103. 奇异目标击毁 · `kill_exotic` · 0.6 秒 · 需要 3 个

```
A sealed glass vessel collapsing inward with a sharp suck of air and a dull thud. No music, no voices.
```

### 104. 护盾破碎 · `shield_break` · 0.5 秒 · 需要 2 个

```
A thick pane of glass breaking with a heavy crack, the pieces falling, a small low thud. No music, no voices.
```

### 105. 分裂者裂开 · `enemy_split` · 0.5 秒 · 需要 2 个

```
A rock splitting in two with a sharp crack and two small thuds. No music, no voices.
```

### 106. 母舰放出小敌人 · `minion_launch` · 0.5 秒 · 需要 2 个

```
A small hatch popping open and a quick rushing launch. No music, no voices.
```

### 107. 子弹被弹开 · `deflect` · 0.5 秒 · 需要 3 个

```
A bullet ricochet off steel, a short rising whine with a scrape of metal. No music, no voices.
```

## 第七组：新机关（游戏里还在借用旧音效）

这组是这两天新加的，生成后我再接进去。

### 108. 按错方向键 · `code_wrong` · 0.5 秒 · 需要 1 个

```
A jammed metal mechanism: a heavy steel bolt hitting a stop and bouncing back with a harsh grinding rattle. Short, dry, unpleasant metal clunk. Realistic, no electronic buzzer, no music, no voices.
```

### 109. 核心叩击 · `core_knock` · 1.5 秒 · 需要 2 个

```
A heavy steel hammer striking a huge thick metal bell plate once: a hard bright metal impact followed by a clean deep ringing tone that fades smoothly. Powerful, resonant, real forged steel. No music, no voices, no electronic sounds.
```

### 110. Boss 终结一击 · `last_blow` · 2.5 秒 · 需要 1 个

```
A gigantic metal firing mechanism released once: a sharp steel trigger crack, then an enormous deep cannon-like metal impact with a massive low boom and a short ringing steel tail. Heavy, brutal and clean. Realistic, no explosion debris, no music, no voices.
```

### 111. 引擎启动 · `engine_start` · 3.0 秒 · 需要 1 个

```
A colossal mechanical engine starting up: a heavy starter clunk, then huge gears and flywheels spinning up from slow to very fast over three seconds, pitch rising, deep metallic rumble growing, ending at full speed. Realistic heavy machinery, no music, no voices, no synth.
```

### 112. 核心外壳合拢 · `core_shell` · 2.0 秒 · 需要 1 个

```
Huge interlocking steel plates rotating and sliding together, then locking into place with one deep resonant metal clamp and a short low boom. Heavy, precise, mechanical. Realistic, no music, no voices, no electronic sounds.
```

### 113. 打楔大锤砸下 · `hammer_blow` · 1.2 秒 · 需要 2 个

```
A huge forging hammer dropping onto a steel wedge: one enormous dead-weight clang with a deep thud, the anvil ringing briefly. Real forge recording, close. No music, no voices.
```

### 114. 钢缆断一股 · `cable_strand` · 0.5 秒 · 需要 3 个

```
One strand of a thick steel wire rope snapping under a blade: a sharp short metallic ping with a small creak. No music, no voices.
```

### 115. 钢缆崩断 · `cable_snap` · 1.2 秒 · 需要 1 个

```
A thick steel cable parting under huge tension: one savage crack and a fast metallic whip through the air, the ends lashing and clattering on steel. No music, no voices.
```

### 116. 铡刀落到底 · `blade_drop` · 0.9 秒 · 需要 1 个

```
A heavy steel guillotine blade slamming shut against its bed: a deep sliding scrape cut off by one solid metal crunch. No music, no voices.
```

### 117. 扭力扳手到位 · `wrench_crack` · 0.5 秒 · 需要 1 个

```
A big torque wrench reaching its setting: one loud sharp mechanical crack of the click mechanism. No music, no voices.
```

### 118. 棘轮回程 · `wrench_ratchet` · 0.5 秒 · 需要 2 个

```
A large steel socket wrench ratchet swung back, a quick dry rattle of three clicks. No music, no voices.
```

### 119. 定位销顶到轮缘 · `pin_ring` · 0.5 秒 · 需要 1 个

```
A steel pin hitting the rim of a spinning iron flywheel, a bright hard clang with a short scrape. No music, no voices.
```

### 120. 定位销推到底 · `pin_home` · 0.7 秒 · 需要 1 个

```
A heavy steel locating pin sliding into a machined hole and bottoming out with a deep precise clunk. No music, no voices.
```

### 121. 飞轮过正时点 · `detent` · 0.5 秒 · 需要 1 个

```
A small spring-loaded ball dropping into a detent on a heavy flywheel, one soft precise tick. No music, no voices.
```

### 122. 保险盖弹开 · `lid_throw` · 0.7 秒 · 需要 1 个

```
A spring-loaded steel safety cover snapping open and hitting its stop with a hard clack. No music, no voices.
```

### 123. 保险盖摔回 · `lid_slam` · 0.6 秒 · 需要 1 个

```
A spring-loaded steel safety cover slamming shut, a sharp heavy metal slap. No music, no voices.
```

### 124. 红钮按到底 · `red_button` · 2.0 秒 · 需要 1 个

```
A big industrial start button pressed home: a solid mechanical clunk, a huge contactor pulling in, and a whole factory of machinery starting to surge up. No music, no voices.
```

### 125. 重型按钮压入 · `button_press` · 0.7 秒 · 需要 2 个

```
A heavy industrial push button being pressed in against a stiff spring and locking with a deep latch clunk. No music, no voices.
```

## 第八组：结局

### 126. 结局爆发一 · `ending_bang` · 7.0 秒 · 需要 1 个

```
The Trinity bomb test as heard far across open desert: a shattering crack, then a long deep rolling thunder echoing back and forth off distant mountains. No music, no voices.
```

### 127. 结局爆发二 · `ending_bang2` · 8.0 秒 · 需要 1 个

```
An enormous explosion rolling over a whole valley, very deep and slow, thunder echoing for many seconds and fading into wind. No music, no voices.
```

### 128. 结局碾碎 · `ending_crunch` · 6.2 秒 · 需要 1 个

```
A giant steel structure being slowly crushed: deep groaning metal, rivets popping, plates buckling and finally folding with a heavy crunch. No music, no voices.
```

### 129. 结局掠过 · `ending_whoosh` · 2.4 秒 · 需要 3 个

```
Something enormous passing very fast overhead: a deep rushing roar of air that swells and tears away. No music, no voices.
```

### 130. 结局碎裂 · `ending_shatter` · 2.6 秒 · 需要 3 个

```
A huge glass ceiling falling and shattering on stone, thousands of pieces scattering in a big hall. No music, no voices.
```

### 131. 结局流星 · `ending_meteor` · 4.6 秒 · 需要 1 个

```
A burning meteor tearing across the sky: a long rushing roar with crackling, passing over and fading far away. No music, no voices.
```

### 132. 烟花升空 · `ending_firework_up` · 0.8 秒 · 需要 4 个

```
A single firework shell launched from a mortar: a thump and a rising whistle. No music, no voices.
```

### 133. 烟花绽放 · `ending_firework` · 2.0 秒 · 需要 4 个

```
A large firework shell bursting high overhead: a deep boom echoing off buildings, then a shower of crackling sparks. No music, no voices.
```

## 第九组：结算与界面（这组大多是你以前选过的，不想换可以跳过）

### 134. 金币入账 · `coin` · 0.5 秒 · 需要 1 个

连续到账时游戏会升高音高。

```
One small brass coin dropping into a metal tray, a clean bright clink. No music, no voices.
```

### 135. 购买 · `purchase` · 0.5 秒 · 需要 3 个

```
A brass cash register key pressed, a short solid mechanical ding. No music, no voices.
```

### 136. 部署新武器 · `upgrade` · 1.0 秒 · 需要 3 个

```
A heavy steel breech closing and locking in three quick mechanical stages, ending in a clear ring. No music, no voices.
```

### 137. 升级·伤害/炮塔 · `upgrade_damage` · 0.5 秒 · 需要 3 个

同一类声音，稳重精确。

```
A heavy machined steel part seating into place, one solid precise thunk. No music, no voices.
```

### 138. 升级·炮塔 · `upgrade_turrets` · 0.5 秒 · 需要 3 个

```
A mechanical assembly clicking together, two quick solid steel clicks. No music, no voices.
```

### 139. 升级·装填 · `upgrade_reload` · 0.5 秒 · 需要 3 个

```
A rifle round seating into the chamber, one dry sharp metal snap. No music, no voices.
```

### 140. 升级·穿透 · `upgrade_pierce` · 0.5 秒 · 需要 3 个

```
A steel punch going through thin plate, one very sharp snap. No music, no voices.
```

### 141. 升级·暴击 · `upgrade_crit` · 0.6 秒 · 需要 3 个

```
A small brass bell tapped once by a mechanism, bright and clean. No music, no voices.
```

### 142. 升级·核心 · `upgrade_core` · 0.7 秒 · 需要 3 个

```
A heavy mechanism locking in with a deep clunk, then a small brass bell ringing out. No music, no voices.
```

### 143. 里程碑 · `milestone` · 0.8 秒 · 需要 2 个

```
A big brass ship's bell struck once, a deep clear ring with a heavy latch dropping under it. No music, no voices.
```

### 144. 一波打完 · `wave_clear` · 0.8 秒 · 需要 2 个

```
A heavy steel gate settling shut with a clean clunk and a short ring. No music, no voices.
```

### 145. 全部通关 · `victory` · 4.0 秒 · 需要 1 个

```
Great cathedral bells ringing out together over a distant crowd, slowly fading in a big open square. No music, no voices.
```

### 146. 防线失守 · `failed` · 2.6 秒 · 需要 1 个

```
A whole power station shutting down: heavy breakers dropping out one by one and a huge generator winding down to silence. No music, no voices.
```

### 147. 尺度跃迁 · `jump` · 7.0 秒 · 需要 1 个

现在是你选过的真实录音。

```
A huge steam turbine spooling from silence up to full speed over six seconds, the air roaring and rising, ending in one deep hit. No music, no voices.
```

### 148. Boss 爆炸 · `boss_death` · 5.0 秒 · 需要 1 个

现在是你选过的真实录音。

```
A huge fuel depot exploding: one violent crack, a towering fireball roar and steel structures collapsing with debris raining down. Real outdoor recording. No music, no voices.
```

### 149. 按钮点击 · `ui_click` · 0.5 秒 · 需要 3 个

```
A small heavy toggle switch flicked once, a short dry click. No music, no voices.
```

### 150. 打开面板 · `ui_open` · 0.5 秒 · 需要 1 个

```
A steel drawer on heavy runners sliding open and stopping with a soft clunk. No music, no voices.
```

### 151. 关闭面板 · `ui_close` · 0.5 秒 · 需要 1 个

```
A steel drawer on heavy runners sliding shut with a soft clunk. No music, no voices.
```

### 152. 不可用 · `ui_deny` · 0.5 秒 · 需要 1 个

```
A locked steel handle rattling once against its stop, a dull double clack. No music, no voices.
```
