# 核心攻防战 · AI 音效与音乐提示词

给 AI 音效生成器用（例如 ElevenLabs Sound Effects），音乐给 Suno。把代码块里的英文整段贴进去，时长按标题填，每条生成 3–4 个，挑最好的。

生成后按「编号_序号」命名（例如 `card_pick_0.wav`），放进 `G:/audio_library/ai_sfx/`。裁剪、响度对齐和装进游戏由 Claude 来做。

上 Steam 前要确认生成器的商用授权，免费账号通常不能商用。

挑选标准：要有真实的质感（金属、气流、爆炸、能量放电），不要游戏界面的“叮”声，不要廉价的合成器“哔哔”声，开头要干脆，不能有空白。

## 第一组：二选一（必做）

### 1. 选中一串 · `card_pick` · 0.4 秒 · 需要 3 个

第一个键按下、选中其中一串时响，另一串同时淡出。三个要略有不同。

```
A heavy mechanical selector locking into place: a solid steel latch snapping shut with a short pneumatic hiss. Tight, punchy and satisfying, close and dry. Realistic heavy machinery, no music, no voices, no beeps.
```

### 2. 两串都没选中 · `card_miss` · 0.3 秒 · 需要 2 个

第一个键两串都不是时，两串一起抖一下。要轻，不能像惩罚。

```
A short dull metallic rattle, like two loose steel plates knocking together once. Soft, quick and low, no impact boom. Realistic, close and dry, no music, no voices, no beeps.
```

## 第二组：连击过载（必做）

### 3. 升到 1 档 · `overload_up_1` · 1.0 秒 · 需要 1 个

```
A heavy turbine spinning up a notch: a rising mechanical whine with a deep ignition thump at the start and a burst of hot air. Powerful but restrained, room to grow. No music, no voices, no beeps.
```

### 4. 升到 2 档 · `overload_up_2` · 1.0 秒 · 需要 1 个

和 1 档同一类声音，更高、更猛。

```
A heavy turbine spinning up hard: a higher rising mechanical whine, a stronger ignition thump and a roaring burst of flame. Intense and building. No music, no voices, no beeps.
```

### 5. 升到满档 · `overload_up_3` · 1.5 秒 · 需要 1 个

```
A massive engine hitting full overdrive: a deep ignition boom, a roaring jet of flame, a turbine screaming up to maximum and holding with crackling energy. Huge, triumphant and aggressive. No music, no voices, no beeps.
```

### 6. 满档燃烧循环 · `overload_burn` · 3 秒 · 需要 1 个

满档期间一直低声垫在底下，要能无缝循环。生成器有 Loop 开关就打开。

```
A steady low roar of a jet engine at full burn with soft crackling flames and a faint high turbine hum. Constant energy from start to end, seamless loop. No music, no voices, no beeps.
```

### 7. 掉档 · `overload_break` · 0.8 秒 · 需要 2 个

按错时掉一档，核心外圈那段光环碎掉。

```
A glowing energy ring cracking and shattering: brittle glass-like crack, a sharp metallic snap and the whoosh of power draining away, ending in a low falling hum. Short and clear. No music, no voices, no beeps.
```

## 第三组：加码短串（必做）

### 8. 金色箭头弹出 · `bonus_appear` · 0.5 秒 · 需要 1 个

```
A quick bright charge-up flare: a short rising shimmer of energy with a crisp metallic flick at the top. Urgent and exciting, a clear signal. No music, no voices, no beeps.
```

### 9. 加码按中 · `bonus_hit` · 1.0 秒 · 需要 2 个

和武器开火同时响，叠在开火声上面，要有“加料”的感觉。

```
A huge golden power surge: a deep punchy impact layered with a bright metallic ring and a rush of crackling energy, like a weapon being supercharged. Heavy, rewarding and explosive. No music, no voices, no beeps.
```

### 10. 加码失手 · `bonus_miss` · 0.4 秒 · 需要 1 个

没按中或超时。不能像惩罚，只是一声泄气。

```
A small fizzle: a short puff of steam and a soft falling spark crackle, quickly fading. Gentle and quiet, not negative. No music, no voices, no beeps.
```

## 第四组：保底冲击波（必做）

### 11. 核心自动冲击波 · `core_guard` · 0.8 秒 · 需要 2 个

小怪贴脸时核心自己放一圈冲击波，大约每 3 秒最多一次，不能盖过武器声。

```
A short heavy pressure blast from a reactor core: a deep muffled thump with a fast ring of air pushing outward and a little metal debris. Firm but compact. No music, no voices, no beeps.
```

## 第五组：还在借用别处声音的武器（建议做）

### 12. 激光炮开火 · `lance_fire` · 1.2 秒 · 需要 2 个

```
A colossal energy cannon firing: a sharp crack of discharge, then a thick searing beam roaring for a moment with deep sub bass and sizzling heat, fading fast. Heavy and violent. No music, no voices.
```

### 13. 星环飞刃旋转 · `blades_spin` · 1.0 秒 · 需要 1 个

```
Three huge steel blades spinning out at high speed: a heavy rotating whoosh that rises and falls, with metal singing in the air and a slicing hiss. Powerful and fast. No music, no voices.
```

### 14. 轨道轰击发射 · `orbit_launch` · 1.2 秒 · 需要 1 个

```
Seven heavy shells launched upward in a quick salvo: rapid deep launch thumps, rushing air and fading rocket hiss climbing into the sky. No music, no voices.
```

### 15. 轨道轰击落地 · `orbit_impact` · 1.0 秒 · 需要 3 个

```
A heavy shell slamming down from orbit: a short incoming whistle then a massive ground-shaking explosion with debris and a deep rumble tail. No music, no voices.
```

### 16. 切割光网收缩 · `net_snap` · 1.0 秒 · 需要 1 个

```
A net of high-tension energy wires snapping taut and tightening: a sharp electric twang, a rising buzzing hum and a slicing hiss as it closes in. No music, no voices.
```

### 17. 打桩钉充能 · `spike_charge` · 0.6 秒 · 需要 1 个

```
Two heavy electromagnetic coils charging around a steel spike: a quick rising electric hum with metal vibrating and rattling under the strain. No music, no voices.
```

### 18. 打桩钉射出 · `spike_launch` · 1.0 秒 · 需要 1 个

```
A giant railgun spike fired straight up: a violent electromagnetic crack, a huge metallic slam of recoil and a supersonic whoosh tearing away into the sky. No music, no voices.
```

### 19. 打桩钉落地 · `spike_impact` · 1.5 秒 · 需要 2 个

```
A massive steel spike falling from the sky and driving into the ground: a rising shriek of falling metal, then a colossal impact, a deep earth-shaking boom, metal ringing and rock debris scattering. No music, no voices.
```

## 第六组：音乐（Suno）

### 20. 核心攻防战主曲（满档完整版）· 需要 1 首

只生成这一首满档完整版，Claude 会把它拆成鼓、贝斯、合成器、氛围几层，按过载档位叠加。

```
Dark minimal techno, 128 BPM, D minor, instrumental, no vocals. Hypnotic filtered synth arpeggio, deep rolling sub bass, punchy four-on-the-floor kick, crisp hi-hats and shuffled percussion, side-chained pads, gated synth stabs, a soaring dark lead, big reverb impacts. Cinematic sci-fi siege, relentless and driving, peak-time energy. Steady groove from start to end, no intro, no breakdown, no outro, seamless loop.
```

### 21. 敌方核心 Boss 战（第 5、10 波）· 需要 1 首

和主曲同调同速，切过去不突兀，但更压迫。

```
Dark industrial techno, 128 BPM, D minor, instrumental, no vocals. Massive distorted kick, menacing detuned bass, metallic percussion hits, alarm-like synth stabs, ominous low brass drones, rising tension. Boss battle against a hostile machine core, heavy and threatening. Steady groove from start to end, no intro, no outro, seamless loop.
```

### 22. 通关结算 · 需要 1 首 · 约 8 秒

```
Short triumphant ending sting, D minor resolving to D major, 128 BPM, dark electronic with a big final hit, a warm swelling pad and a rising lead, then fading out. Instrumental, no vocals, about 8 seconds.
```

## 第七组：新加的 5 种武器（2026-11-02 重做后）

规则同上：每条生成 3–4 个挑最好的，按「编号_序号」命名放进 `G:/audio_library/ai_sfx/siege/`。标“循环”的要能无缝循环，生成器有 Loop 开关就打开。

### 跳弹光轮

#### 23. 光轮蓄力掷出 · `chakram_throw` · 1.0 秒 · 需要 1 个

```
A massive heavy steel wheel spun up and hurled: a deep grinding wind-up, a heavy release thump and a low powerful whirring hum as tons of metal spin through the air. Weighty, slow and menacing. No music, no voices, no beeps.
```

#### 24. 光轮砸中、啃咬 · `chakram_hit` · 0.6 秒 · 需要 3 个

每弹一次响一次，三个要略有不同。

```
A huge spinning steel wheel slamming into armor and grinding into it: a deep heavy metal impact, a harsh shrieking grind with sparks, then a lower wrenching scrape as it tears free. Brutal and weighty. No music, no voices, no beeps.
```

#### 25. 光轮飞回被接住 · `chakram_catch` · 0.5 秒 · 需要 1 个

```
A spinning steel disc slowing down and slamming into a heavy mechanical dock: a descending whir, then a solid locking clunk with a short pneumatic hiss. Satisfying and heavy. No music, no voices, no beeps.
```

### 钢针风暴

#### 26. 枪管转速拉起 · `needles_spinup` · 0.6 秒 · 需要 1 个

```
A six-barrel rotary cannon spinning up from rest: a rising electric motor whine with clattering gears accelerating to a blur. Tense and mechanical, no shots yet. No music, no voices, no beeps.
```

#### 27. 加特林连射 · `needles_fire` · 2 秒 · 循环 · 需要 1 个

```
A rotary gatling cannon firing continuously at an extremely high rate: a dense ripping roar of shots blending into one buzzsaw tone, rattling metal and brass casings tinkling. Powerful and relentless from start to end, seamless loop. No music, no voices.
```

#### 28. 莲花开放 · `needles_bloom` · 0.8 秒 · 需要 1 个

几百根针在核心周围展开成一朵莲花，蓄力。

```
Hundreds of thin steel needles unfolding at once like a metal flower opening: a shimmering cascade of fine metallic chimes and blades sliding out, rising into a tense humming charge. Elegant and ominous. No music, no voices, no beeps.
```

#### 29. 万箭齐发 · `needles_volley` · 1.2 秒 · 需要 2 个

```
A thousand steel needles launched in the same instant: a massive sharp burst, a dense hiss of countless projectiles tearing through the air in every direction, and a long whooshing tail. Overwhelming and sharp. No music, no voices.
```

#### 30. 针扎中目标 · `needles_hit` · 0.15 秒 · 需要 3 个

会响得很密，要短、要轻。

```
A tiny steel needle punching into metal: a short sharp tick with a faint ringing ping. Very short and light, close and dry. No music, no voices, no beeps.
```

### 宇宙裂缝（地裂）

#### 31. 空间撕开 · `rift_tear` · 1.5 秒 · 需要 2 个

```
The fabric of space being violently torn open: a deep sub-bass boom, a long ripping crackle like enormous sheets of glass and cloth tearing at once, and a cold hollow whoosh into a vast empty void. Huge, eerie and powerful. No music, no voices.
```

#### 32. 裂缝迸裂 · `rift_burst` · 0.5 秒 · 需要 3 个

裂缝沿途每一处爆开时响，三个要略有不同。

```
A shard of space shattering outward from a rift: a sharp crystalline glass break with a short cold energy crack and a brief airless pop. Crisp and icy, close. No music, no voices, no beeps.
```

#### 33. 碎片被吸回、裂缝合拢 · `rift_close` · 1.2 秒 · 需要 1 个

```
A rift in space sealing shut: a reversed whoosh sucking inward, fine glass fragments being pulled back and tinkling into silence, ending with a deep soft closing thud. Eerie, cold and calm. No music, no voices, no beeps.
```

### 等离子炬（原喷焰，2026-11-02 改成等离子体）

#### 34. 线圈锁上充能 · `plasma_coil` · 0.4 秒 · 需要 3 个

装配时每个磁约束线圈卡上炮管时响。

```
A heavy magnetic coil clamping onto a metal barrel: a solid mechanical clunk followed by a sharp electrical crackle and a short rising capacitor whine. Crisp and powerful, close. No music, no voices, no beeps.
```

#### 35. 等离子束点燃 · `plasma_ignite` · 0.6 秒 · 需要 1 个

```
A plasma torch igniting: a sharp electric snap, a deep magnetic thrum and a searing blast of ionized gas roaring out. Hot, electric and powerful, sci-fi but realistic. No music, no voices, no beeps.
```

#### 36. 持续喷射 · `plasma_loop` · 2 秒 · 循环 · 需要 1 个

```
A continuous stream of superheated plasma: a dense electric roar with crackling arcs, a deep humming magnetic field and a hissing searing rush. Constant from start to end, seamless loop. No music, no voices.
```

#### 37. 熄火、散热、拆卸 · `plasma_vent` · 1.0 秒 · 需要 1 个

```
A plasma torch shutting down: the electric roar cutting off with a fading crackle, then a strong hiss of venting hot gas and heavy coils sliding off metal with clanks. Mechanical and satisfying. No music, no voices, no beeps.
```

#### 38. 电离云噼啪 · `plasma_cloud` · 2 秒 · 循环 · 需要 1 个

垫在底下，要小声。

```
A lingering cloud of ionized gas: soft irregular electric crackles and tiny static pops over a faint low hum. Quiet and steady, seamless loop. No music, no voices.
```

### 爬行雷（蜘蛛雷）

#### 39. 弹出摇篮 · `crawler_deploy` · 0.5 秒 · 需要 1 个

```
Small robotic spider mines popping out of their cradles: quick mechanical latches releasing, tiny metal legs snapping open and a light hop. Crisp and mechanical, close. No music, no voices, no beeps.
```

#### 40. 爬行 · `crawler_skitter` · 1.5 秒 · 循环 · 需要 1 个

```
Several small metal robot spiders skittering fast across a hard floor: rapid light tapping of thin metal legs and soft servo whirs. Busy and creepy, steady, seamless loop. No music, no voices, no beeps.
```

#### 41. 扑跳 · `crawler_leap` · 0.3 秒 · 需要 2 个

```
A small robotic mine springing into the air: a sharp spring release twang and a quick servo whine rising. Short and snappy. No music, no voices, no beeps.
```

#### 42. 引爆 · `crawler_blast` · 1.0 秒 · 需要 3 个

```
A compact mine exploding on contact: a punchy explosion with a sharp crack, metal shrapnel scattering and a short rumble tail. Tight and powerful, not huge. No music, no voices.
```
