# 双人对战：AI 音效与配乐提示词（替换用）

双人对战的音效现在都是用本地真实录音做的（`tools/sfx_duel.py`）。哪个听着不满意，就把下面对应的英文提示词复制到 ElevenLabs 的 Sound Effects 里生成。

把喜欢的那条下载后改成 `键名_任意字.mp3` 的形式（例如 `duel_stick_a.mp3`），放进 `G:\audio_library\ai_sfx\duel\`，告诉我，我来裁剪、对齐响度、装进游戏。

| 键名 | 在游戏里是什么 | 提示词（英文，直接复制） |
|---|---|---|
| duel_stick | 左方操纵杆被猛扳到底、撞上挡块 | Heavy industrial joystick slammed hard into a steel end stop, short dense metal clunk with a low thud, no reverb tail, 0.3 seconds |
| duel_round | 一发炮弹推进弹膛 | Single heavy cartridge pushed into a metal breech, crisp short metallic click-clack, close mic, 0.15 seconds |
| duel_breech | 枪机砸上闭锁并击发 | Massive rifle bolt slamming shut followed instantly by a deep cannon discharge, punchy, sci-fi military, 0.8 seconds |
| duel_eject | 按错时弹被退出、散落 | Several brass shells ejected from a jammed breech and clattering on a steel floor, mechanical rattle, 0.6 seconds |
| duel_dial | 右方重型转盘甩到限位急停 | Heavy precision rotary dial spun fast and stopping hard against a detent, sharp high-tech mechanical clack with a ringing steel undertone, 0.3 seconds |
| duel_lock | 转盘锁环合上 | Large futuristic locking ring clamping shut, heavy hydraulic lock with a metallic ring, 0.9 seconds |
| duel_ratchet | 转盘带棘轮转回零位 | Fast ratchet clicks as a heavy dial winds back to zero, precise mechanical ticks, 0.4 seconds |
| duel_pass | 空袭机高速掠过 | Futuristic attack aircraft screaming past at high speed, plasma engine whine with a deep rumble, doppler pass by, 1.8 seconds |
| duel_cannon | 空袭机机炮 | Heavy aircraft autocannon single shot, sharp punchy burst with a low boom, sci-fi military, 0.3 seconds |
| duel_hit | 弹丸打中护盾或跳弹 | Bullet striking an energy shield and ricocheting off metal, sharp zing with a hard impact, 0.4 seconds |
| duel_bomb | 地毯炸弹、无人机、坠机的爆炸 | Medium aerial bomb explosion on the ground, punchy blast with debris, outdoor, 1.3 seconds |
| duel_heavy | 重磅炸弹（会升蘑菇云） | Huge heavy bomb detonation, deep ground-shaking boom rolling into a long low rumble, cinematic, 3.5 seconds |
| duel_lock_on | 轨道打击锁定目标 | Orbital targeting system locking on, two fast urgent electronic beeps with a laser charge, 0.6 seconds |
| duel_incoming | 轨道弹从天上落下 | Projectile falling from orbit, rising high-pitched scream and roar getting louder, ends abruptly at impact, 1.5 seconds |
| duel_orbital | 轨道打击命中 | Orbital kinetic strike hitting the ground, enormous cinematic impact, sub bass drop, debris raining down, 4 seconds |
| duel_coilgun | 线圈炮塔开火 | Compact coilgun turret firing, electromagnetic snap with a metallic punch, sci-fi, 0.4 seconds |
| duel_deploy | 炮塔伸腿、升起 | Small armored turret deploying, servo motors whirring then legs locking into the ground with a heavy thunk, 1 second |
| duel_drone_hit | 自杀无人机撞上爆炸 | Small kamikaze drone exploding on impact, sharp blast with electronic crackle, 0.8 seconds |
| duel_touchdown | 空袭机降落到平台 | Heavy VTOL aircraft landing gear touching down on a metal pad, solid metallic thump with a hydraulic settle, 0.5 seconds |
| duel_load | 机械臂把弹药挂上机腹 | Robotic loader arm clamping a munition onto an aircraft pylon, mechanical latch clunk with a small servo, 0.4 seconds |
| duel_liftoff | 空袭机垂直起飞 | VTOL aircraft lifting off on full thrust, roaring jet engines rising in power, 2 seconds |

## 配乐（Suno，替换用）

目前对战用的是游戏里原有的曲子：对战中放《Orbital Defense Ostinato》，决胜局切到 boss 战的激烈曲，大厅沿用标题曲。想要专属对战曲的话，把下面这段贴进 Suno 生成（纯音乐）。要上 Steam 的版本，记得用 Pro 账号生成。

> Instrumental, hard sci-fi battle theme for a two-player artillery duel, 128 BPM, driving pulsing synth bass ostinato, tight electronic drums, low brass and cello stabs, metallic percussion hits, tense and relentless, builds in waves, cinematic, no vocals, seamless loop
