# 拉杆与小互动音效 · AI 生成提示词

给 AI 音效生成器用（例如 ElevenLabs Sound Effects）。把代码块里的英文整段贴进去，时长按标题填，每条生成 3–4 个，挑最好的。

生成后按「编号_序号」命名（例如 `lever_notch_0.wav`、`lever_notch_1.wav`），放进 `G:/audio_library/ai_sfx/`。裁剪、响度对齐和装进游戏由 Claude 来做。

上 Steam 前要确认生成器的商用授权，免费账号通常不能商用。

挑选标准：要像真实的重型金属机械，不要科幻电子音，不要游戏界面的“叮”声，也不要带音乐感的音高。开头要干脆，不能有空白。

## 第一组：拉杆（必做）

### 1. 齿轮转动循环 · `gear_loop` · 3 秒 · 需要 1 个

拖动拉杆时持续播放，音量和速度跟着手柄变化。生成器有 Loop 开关就打开。

```
Large cast iron gears meshing and turning at a steady medium speed inside a heavy artillery breech mechanism. Continuous rhythmic metal teeth clacking, deep mechanical grinding, oily heavy machinery, steel on steel. Dry and close, constant energy from start to end, seamless loop. No music, no voices, no electronic sounds.
```

### 2. 拉杆弹出 · `lever_pop` · 1.0 秒 · 需要 1 个

```
A massive steel lever being released and swinging out of its housing: a heavy spring latch snapping open, a thick metal bolt sliding, then a solid clank as it stops. Heavy artillery mechanism, close and dry. Realistic metal, no music, no voices, no electronic sounds.
```

### 3. 过卡位 · `lever_notch` · 0.5 秒 · 需要 3 个

每过一道卡位响一次，三个要略有不同，避免重复感。

```
One heavy steel pawl dropping into a large ratchet tooth: a single hard metal clack with a short low thud, like a tank turret lock engaging one notch. Very sharp attack, short dry tail, thick cast iron weight. Realistic, no music, no voices, no reverb.
```

### 4. 中途松手滑回 · `lever_slip` · 0.8 秒 · 需要 1 个

```
A heavy metal lever sliding backward along a toothed steel rack: a fast descending run of ratchet clicks over a scraping metal slide, ending in a dull stop. Realistic machinery, close and dry, no music, no voices.
```

### 5. 拉杆锁死 · `lever_thunk` · 1.2 秒 · 需要 1 个

这是整个操作最爽的一下，要又重又实。

```
A colossal steel breech block slamming shut and locking into place on a heavy naval gun: an enormous metal impact with a deep low-end thump and a hard latch crack at the same instant. Massive weight, thick steel, very sharp attack, short heavy decay. Realistic, no music, no voices, no explosion.
```

### 6. 锁死后的金属回响 · `lever_slam` · 3.0 秒 · 需要 1 个

和上一条同时播放，负责余韵。

```
The long metallic ring-out after a giant steel door slams inside a vast empty armored hull: deep resonant steel hum slowly fading, low rumble, faint vibrating metal plates. Starts at full level immediately with no attack sound. Realistic, no music, no voices.
```

## 第二组：指令输入（必做）

### 7. 按对方向键 · `code_key` · 0.25 秒 · 需要 3 个

```
A single heavy metal switch being thrown on a military fire control panel: a crisp, solid steel click with a tiny mechanical thud. Very short, dry and close, no ringing. Realistic hardware, not a keyboard, no electronic beep, no music.
```

### 8. 按错方向键 · `code_wrong` · 0.5 秒 · 需要 1 个

```
A jammed metal mechanism: a heavy steel bolt hitting a stop and bouncing back with a harsh grinding rattle. Short, dry, unpleasant metal clunk. Realistic, no electronic buzzer, no music, no voices.
```

## 第三组：小互动（必做）

### 9. 核心叩击 · `core_knock` · 1.5 秒 · 需要 2 个

```
A heavy steel hammer striking a huge thick metal bell plate once: a hard bright metal impact followed by a clean deep ringing tone that fades smoothly. Powerful, resonant, real forged steel. No music, no voices, no electronic sounds.
```

### 10. Boss 终结一击 · `last_blow` · 2.5 秒 · 需要 1 个

```
A gigantic metal firing mechanism released once: a sharp steel trigger crack, then an enormous deep cannon-like metal impact with a massive low boom and a short ringing steel tail. Heavy, brutal and clean. Realistic, no explosion debris, no music, no voices.
```

## 第四组：水滴

### 11. 水滴蓄能 · `ult_droplet` · 1.15 秒 · 需要 1 个

要替换的就是发射前那声“呱”。声音要一路上升，在结尾最强处干脆停住，后面接贯穿音效。

```
A pure crystalline tone rising smoothly in pitch and intensity, like a wet finger circling a giant glass bowl and accelerating, clean and perfectly smooth, growing tense and ending abruptly at its loudest point with no decay. No croak, no vocal quality, no wobble, no bass, no music, no voices.
```

## 第五组：跃迁（选做）

现在用的是素材库录音。你试听后不满意再生成。

### 12. 尺度跃迁 · `jump` · 7 秒 · 需要 1 个

```
A massive starship engine spooling up for a hyperspace jump: a deep metal rumble building steadily, turbine pitch climbing over several seconds, heavy structural vibration, rising to a huge air-pressure release at the end. Cinematic but realistic, no music, no choir, no synth chords, no voices.
```

### 13. Boss 爆炸 · `boss_death` · 4 秒 · 需要 1 个

```
A gigantic metal structure exploding in deep space: an instant huge blast with a very deep low-end boom, tearing steel, then heavy debris and metal fragments scattering and fading. Powerful and realistic, no music, no voices, no synth.
```

## 第六组：核心升级

### 14. 引擎启动 · `engine_start` · 3 秒 · 需要 1 个

推闸到底后播放，所有齿轮从慢到飞转。

```
A colossal mechanical engine starting up: a heavy starter clunk, then huge gears and flywheels spinning up from slow to very fast over three seconds, pitch rising, deep metallic rumble growing, ending at full speed. Realistic heavy machinery, no music, no voices, no synth.
```

### 15. 核心外壳合拢 · `core_shell` · 2 秒 · 需要 1 个

核心变形时，新的一层外壳锁上去的声音。

```
Huge interlocking steel plates rotating and sliding together, then locking into place with one deep resonant metal clamp and a short low boom. Heavy, precise, mechanical. Realistic, no music, no voices, no electronic sounds.
```

## 第七组：手拉飞轮

局内飞轮和试验场共用。16、17、18、20 已接入（tools/sfx_ai_flywheel.py）；19 还没生成，现在借拉杆的重击声。

### 16. 猛拉绳子 · `cord_pull` · 0.8 秒 · 需要 3 个

每拉一把响一次，三个力度略有不同。

```
A strong hand yanking a thick starter rope out of a heavy recoil drum on an old stationary engine: a fast rough rope rasp through a steel guide, the drum groaning as it takes the load. Sharp start, dry and close. Realistic, no music, no voices, no electronic sounds.
```

### 17. 压缩咳嗽 · `fly_cough` · 0.5 秒 · 需要 3 个

飞轮转过压缩点时响一次，没转起来时一下一下地顶手。

```
One compression stroke of a big single-cylinder diesel being turned over by hand without starting: a thick low chuff of air pushing through a valve and a dull heavy piston thud inside a cast iron block. Short and dry, close microphone. Realistic, no music, no voices, no reverb.
```

### 18. 飞轮转动循环 · `fly_spin` · 3 秒 · 需要 1 个

持续播放，音调和音量由游戏跟着转速调。生成器有 Loop 开关就打开。

```
A heavy cast iron flywheel spinning freely at a steady medium speed on greased bearings: a smooth low whirring hum with a faint rhythmic rush of air past the spokes and a light bearing rumble. Constant energy from start to end, seamless loop. Realistic machinery, no music, no voices, no electronic sounds.
```

### 19. 飞轮起转 · `fly_catch` · 1.8 秒 · 需要 1 个

转速到位的那一下，要有“终于着了”的爽感。

```
A large old diesel engine finally catching after being hand started: one hard mechanical thump, two quick firing kicks, then the heavy flywheel surging up into a deep steady roar. Punchy start, thick cast iron weight, close and dry. Realistic, no music, no voices, no electronic sounds.
```

### 20. 绳子收回 · `cord_return` · 0.7 秒 · 需要 1 个

松手后绳子自己卷回去。

```
A starter rope snapping back into its recoil drum: a quick whirring spring rewind with rope rattling through a steel guide, ending in the wooden handle knocking once against the housing. Close and dry. Realistic, no music, no voices.
```

## 第八组：放气闸（傅里叶分解的启动器）

玩家把三个气栓一个个往上拔。气声已用真实录音（tools/sfx_bleed.py，Sonniss 的 Steam Blast），下面第 22、23 条想换更好的再生成；第 21 条棘爪卡位现在还借拉杆声。

### 21. 棘爪卡位 · `bleed_pawl` · 0.2 秒 · 需要 3 个

每转过一齿响一次，一次启动响十二下。

```
One heavy steel ratchet pawl dropping into the next tooth of a large cast iron gear: a short dense metallic clack with a little spring ring after it. Dry and close, very short. Realistic, no music, no voices, no reverb.
```

### 22. 气栓崩开 · `bleed_pop` · 0.6 秒 · 需要 3 个

气栓被压力顶飞的那一下，紧接一股气。

```
A steel plug blown out of a pressure vessel: a sharp hard pop of metal letting go, then an immediate violent burst of steam. Punchy start, short tail. Close and dry. Realistic, no music, no voices, no electronic sounds.
```

### 23. 高压喷气循环 · `bleed_jet` · 3 秒 · 需要 1 个

三个气室全开时持续喷，声音大小跟着开了几个气室变。生成器有 Loop 开关就打开。

```
Steam jetting hard out of a pressure cooker valve: a fierce steady high pressure hiss with a thin rattling whistle on top of it. Constant energy from start to end, seamless loop. Realistic, no music, no voices, no electronic sounds.
```

## 第九组：大招启动器的力量感

现在都借拉杆的声音。

### 24. 活塞压到底 · `ram_slam` · 1 秒 · 需要 2 个

曼德博的油泵压到底，整管油一下冲进油箱。

```
A huge hydraulic ram slamming to the bottom of its cylinder and forcing thick oil through a pipe into a steel tank: one enormous dull impact, a violent gurgling surge of oil, and the tank walls booming. Massive weight, close and dry. Realistic, no music, no voices, no electronic sounds.
```

### 25. 弹射 · `sling_fire` · 0.8 秒 · 需要 1 个

水滴的弹射器松手那一下。

```
A giant steel catapult releasing: heavy bands snapping free with a deep twang, then a very fast metallic object tearing away through the air with a sharp rising whoosh. Punchy start. Realistic, no music, no voices.
```
