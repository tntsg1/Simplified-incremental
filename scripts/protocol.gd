extends RefCounted
# Last Light Protocol: the run's cards (drafted three at a time), the permanent star
# chart bought with afterglow, and the doom level the run was started on.
# Every effect is a named number; the sim asks fx("dmg") and folds it into its formulas.
#   card fx stack per copy; star nodes and doom levels add once.
# Text pairs are [Chinese, English]; tools/extract_strings.py collects them for translation.

# In-run roguelite layer (card drafts, route forks, wave events, build skills): switched off by
# the player's call. The code stays; tests turn it back on per run with combat.roguelite = true.
const ROGUELITE := false

const RARITY_WEIGHT: Array[float] = [70.0, 25.0, 5.0]
const RARITY_NAME: Array = [["普通", "COMMON"], ["稀有", "RARE"], ["传奇", "LEGENDARY"]]

# Keys that multiply (value adds to a ×1 base per copy, stacking multiplicatively).
const MULTIPLY: Array[String] = ["dmg", "rate", "cash", "bossdmg", "ult", "body", "cover", "afterglow"]

const CARDS: Dictionary = {
	"high_explosive": {"t": "", "r": 0, "n": ["高爆装药", "High Explosive"], "d": ["伤害 +20%", "Damage +20%"], "fx": {"dmg": 0.2}},
	"quick_load": {"t": "", "r": 0, "n": ["快速装填", "Quick Load"], "d": ["射速 +15%", "Fire rate +15%"], "fx": {"rate": 0.15}},
	"calibration": {"t": "cull", "r": 0, "n": ["瞄准校正", "Sight Calibration"], "d": ["暴击率 +8%", "Critical chance +8%"], "fx": {"crit": 0.08}},
	"war_bonds": {"t": "", "r": 0, "n": ["战争债券", "War Bonds"], "d": ["资金收益 +20%", "Funds earned +20%"], "fx": {"cash": 0.2}},
	"bulk_order": {"t": "", "r": 0, "n": ["批量采购", "Bulk Order"], "d": ["升级价格 -12%", "Upgrade prices -12%"], "fx": {"cost": -0.12}},
	"armor_piercer": {"t": "cull", "r": 0, "n": ["破甲弹", "Armor Piercer"], "d": ["对巨型威胁伤害 +30%", "Damage to colossal threats +30%"], "fx": {"bossdmg": 0.3}},
	"charge_cell": {"t": "", "r": 0, "n": ["聚能电池", "Charge Cell"], "d": ["大招充能速度 +25%", "Ultimate charges 25% faster"], "fx": {"ult": 0.25}},
	"reinforced": {"t": "", "r": 0, "n": ["加固", "Reinforced"], "d": ["防线所受伤害 -25%", "Defense takes 25% less damage"], "fx": {"breach": -0.25}},
	"turret_mesh": {"t": "", "r": 0, "n": ["炮塔网络", "Turret Mesh"], "d": ["每座炮塔额外 +2% 全体系火力", "Each turret adds another 2% to total firepower"], "fx": {"turret": 0.02}},
	"resonance": {"t": "", "r": 0, "n": ["天体共振", "Body Resonance"], "d": ["改造天体的火力 +40%", "Converted bodies fire 40% harder"], "fx": {"body": 0.4}},
	"wide_fuse": {"t": "blast", "r": 0, "n": ["广域引信", "Wide Fuse"], "d": ["范围覆盖 +25%", "Coverage +25%"], "fx": {"cover": 0.25}},
	"interest": {"t": "", "r": 0, "n": ["复利", "Compound Interest"], "d": ["每波开始时获得当前资金 4% 的利息（不超过本波收益的 2 倍）", "Each wave pays 4% interest on your funds (at most twice the wave's income)"], "fx": {"interest": 0.04}},
	"chain_reaction": {"t": "blast", "r": 1, "n": ["连爆", "Chain Reaction"], "d": ["击毁敌人时 25% 概率引爆，波及附近敌人", "Kills have a 25% chance to detonate and hit nearby threats"], "fx": {"burst": 0.25}},
	"arc": {"t": "shock", "r": 1, "n": ["电弧", "Arc"], "d": ["暴击时 30% 概率跳向最近的另一个目标（50% 伤害）", "Critical hits have a 30% chance to arc to the next target (50% damage)"], "fx": {"chain": 0.3}},
	"execution": {"t": "cull", "r": 1, "n": ["处决协议", "Execution"], "d": ["巨型威胁生命低于 20% 时，受到的伤害 ×2", "Colossal threats below 20% take double damage"], "fx": {"execute": 1.0}},
	"bounty": {"t": "", "r": 1, "n": ["猎头", "Bounty"], "d": ["精英敌人的资金 ×3", "Elites pay three times as much"], "fx": {"elite": 2.0}},
	"opening_salvo": {"t": "", "r": 1, "n": ["先手", "Opening Salvo"], "d": ["巨型威胁出现时，大招立刻充能 50%", "When a colossal threat appears, your ultimate gains 50% charge"], "fx": {"ultboss": 0.5}},
	"glass_cannon": {"t": "", "r": 1, "n": ["玻璃大炮", "Glass Cannon"], "d": ["伤害 +50%，防线所受伤害 +50%", "Damage +50%, defense takes 50% more damage"], "fx": {"dmg": 0.5, "breach": 0.5}},
	"overclock": {"t": "", "r": 1, "n": ["超频", "Overclock"], "d": ["射速 +35%，升级价格 +15%", "Fire rate +35%, upgrade prices +15%"], "fx": {"rate": 0.35, "cost": 0.15}},
	"killing_edge": {"t": "cull", "r": 1, "n": ["致命锋芒", "Killing Edge"], "d": ["暴击伤害 +100%", "Critical damage +100%"], "fx": {"critx": 1.0}},
	"time_dilation": {"t": "", "r": 1, "n": ["时间膨胀", "Time Dilation"], "d": ["巨型威胁的撞击倒计时 +25%", "Colossal threats take 25% longer to impact"], "fx": {"bosstime": 0.25}},
	"windfall": {"t": "", "r": 1, "n": ["意外之财", "Windfall"], "d": ["立即获得相当于本波全部收益 1.5 倍的资金", "Gain 1.5 times this wave's full income right now"], "fx": {"windfall": 1.5}},
	"belt_feed": {"t": "", "r": 0, "n": ["弹链供弹", "Belt Feed"], "d": ["射速 +10%，伤害 +6%", "Fire rate +10%, damage +6%"], "fx": {"rate": 0.1, "dmg": 0.06}},
	"capacitor": {"t": "", "r": 0, "n": ["电容阵列", "Capacitor Bank"], "d": ["大招充能速度 +15%，伤害 +8%", "Ultimate charges 15% faster, damage +8%"], "fx": {"ult": 0.15, "dmg": 0.08}},
	"shield_array": {"t": "", "r": 0, "n": ["护盾阵列", "Shield Array"], "d": ["防线所受伤害 -15%，巨型威胁撞击倒计时 +5%", "Defense takes 15% less damage, colossal threats take 5% longer to impact"], "fx": {"breach": -0.15, "bosstime": 0.05}},
	"volley": {"t": "", "r": 1, "n": ["齐射指令", "Volley Order"], "d": ["射速 +25%，每座炮塔额外 +1% 全体系火力", "Fire rate +25%, each turret adds another 1% to total firepower"], "fx": {"rate": 0.25, "turret": 0.01}},
	"surge_core": {"t": "", "r": 1, "n": ["涌能核心", "Surge Core"], "d": ["大招充能速度 +40%，巨型威胁出现时充能 25%", "Ultimate charges 40% faster and gains 25% when a colossal threat appears"], "fx": {"ult": 0.4, "ultboss": 0.25}},
	"counter_battery": {"t": "", "r": 1, "n": ["反击炮群", "Counter Battery"], "d": ["对巨型威胁伤害 +25%，防线所受伤害 -10%", "Damage to colossal threats +25%, defense takes 10% less damage"], "fx": {"bossdmg": 0.25, "breach": -0.1}},
	# Burn: hits set threats on fire; the fire spreads, bursts and finally doubles.
	"ignite": {"t": "burn", "key": true, "r": 0, "n": ["引燃", "Ignite"], "d": ["命中点燃敌人：3 秒内再造成本次伤害 45% 的灼烧，最多叠 3 层（巨型威胁可叠 6 层）", "Hits set threats on fire: 45% of the hit again over 3 s, stacking 3 times (6 on colossal threats)"], "fx": {"burn": 1.0}},
	"fuel": {"t": "burn", "needs": ["ignite"], "r": 0, "n": ["助燃剂", "Accelerant"], "d": ["灼烧伤害 +40%", "Burn damage +40%"], "fx": {"burnpow": 0.4}},
	"napalm": {"t": "burn", "needs": ["ignite"], "r": 0, "n": ["凝固汽油", "Napalm"], "d": ["灼烧时间 +50%，层数上限 +2", "Burns last 50% longer and stack 2 more times"], "fx": {"burntime": 0.5, "burnstack": 2}},
	"wildfire": {"t": "burn", "needs": ["ignite"], "r": 1, "n": ["野火", "Wildfire"], "d": ["燃烧中的敌人死亡时，火焰蔓延到附近 2 个敌人", "Burning threats spread their fire to 2 neighbours when they die"], "fx": {"spread": 2}},
	"searing": {"t": "burn", "needs": ["ignite"], "r": 1, "n": ["炽痕", "Searing"], "d": ["对燃烧中的敌人伤害 +30%", "Damage to burning threats +30%"], "fx": {"vsburn": 0.3}},
	# Frost: hits slow, stacks freeze, frozen threats take more and can shatter.
	"chill_wave": {"t": "frost", "key": true, "r": 0, "n": ["寒流", "Cold Front"], "d": ["命中使敌人减速 12%，叠到 5 层冻结 1.5 秒；巨型威胁不会冻结，但每层冰让它的撞击倒计时慢 8%", "Hits slow threats 12%; five stacks freeze them for 1.5 s. Colossal threats never freeze, but each ice mark slows their countdown by 8%"], "fx": {"chill": 1.0}},
	"deep_freeze": {"t": "frost", "needs": ["chill_wave"], "r": 0, "n": ["深冻", "Deep Freeze"], "d": ["冻结时间 +1 秒", "Freezes last 1 s longer"], "fx": {"freezetime": 1.0}},
	"brittle": {"t": "frost", "needs": ["chill_wave"], "r": 0, "n": ["脆化", "Brittle"], "d": ["对冻结的敌人伤害 +40%", "Damage to frozen threats +40%"], "fx": {"vsfrozen": 0.4}},
	"permafrost": {"t": "frost", "needs": ["chill_wave"], "r": 1, "n": ["永冻层", "Permafrost"], "d": ["每层减速 +6%，冻结所需层数 -1", "Each stack slows 6% more; one stack fewer to freeze"], "fx": {"chillpow": 0.06, "freezeat": -1}},
	"shatter": {"t": "frost", "needs": ["chill_wave"], "r": 1, "n": ["冰棱", "Ice Spikes"], "d": ["冻结的敌人被击毁时迸出冰棱，伤及附近 5 个敌人", "Frozen threats burst into ice spikes on death, hitting 5 neighbours"], "fx": {"shatter": 1.0}},
	# Shock: hits throw arcs that hop between threats; shocked threats take more.
	"conductor": {"t": "shock", "key": true, "r": 0, "n": ["导电", "Conductor"], "d": ["命中 20% 概率放出电弧，在敌人间跳跃 2 次（60% 伤害）", "Hits have a 20% chance to throw an arc that hops twice between threats (60% damage)"], "fx": {"zap": 0.2}},
	"high_voltage": {"t": "shock", "needs": ["conductor", "arc"], "r": 0, "n": ["高压", "High Voltage"], "d": ["电弧伤害 +50%", "Arc damage +50%"], "fx": {"arcdmg": 0.5}},
	"relay": {"t": "shock", "needs": ["conductor", "arc"], "r": 0, "n": ["跃迁导线", "Relay Coil"], "d": ["电弧多跳 2 次", "Arcs hop 2 more times"], "fx": {"hops": 2}},
	"static_field": {"t": "shock", "needs": ["conductor", "arc"], "r": 1, "n": ["静电场", "Static Field"], "d": ["被电弧击中的敌人 3 秒内受到伤害 +25%", "Threats struck by an arc take 25% more damage for 3 s"], "fx": {"shocked": 0.25}},
	# Blast: kills detonate.
	"timed_fuse": {"t": "blast", "key": true, "r": 0, "n": ["定时引信", "Timed Fuse"], "d": ["击毁敌人 20% 概率引爆，波及附近 4 个敌人", "Kills have a 20% chance to detonate and hit 4 neighbours"], "fx": {"burst": 0.2}},
	"blast_cap": {"t": "blast", "needs": ["timed_fuse", "chain_reaction", "supernova"], "r": 0, "n": ["高能炸药", "Blasting Cap"], "d": ["爆炸伤害 +50%", "Blast damage +50%"], "fx": {"burstdmg": 0.5}},
	"sympathetic": {"t": "blast", "needs": ["timed_fuse", "chain_reaction", "supernova"], "r": 1, "n": ["殉爆", "Sympathetic Detonation"], "d": ["爆炸范围 +40%，引爆概率 +10%", "Blast radius +40%, detonation chance +10%"], "fx": {"burstrad": 0.4, "burst": 0.1}},
	# Cull: weakened threats are finished outright.
	"cull_line": {"t": "cull", "key": true, "r": 0, "n": ["斩杀线", "Cull Line"], "d": ["敌人生命低于 10% 时直接击毁（巨型威胁除外）", "Threats below 10% HP are destroyed outright (not colossal threats)"], "fx": {"cull": 0.1}},
	"headhunter": {"t": "cull", "needs": ["cull_line"], "r": 1, "n": ["赏金斩首", "Headhunter"], "d": ["每次斩杀额外获得一份击毁资金", "Every cull pays one more kill's worth of funds"], "fx": {"cullcash": 1.0}},
	# Reactions: two elements on one threat react. These cards strengthen a reaction.
	"thermal_shock": {"t": "frost", "needs_all": ["ignite", "chill_wave"], "r": 1, "n": ["相变引擎", "Phase Engine"], "d": ["相变伤害 ×2（需要引燃 + 寒流）", "Phase Shift deals double (needs Ignite + Cold Front)"], "fx": {"vapor": 1.0}},
	"overload_core": {"t": "shock", "needs_all": ["ignite", "conductor"], "r": 1, "n": ["等离子核心", "Plasma Core"], "d": ["等离子爆伤害 +80%，击退更远（需要引燃 + 导电）", "Plasma Burst deals 80% more and knocks back further (needs Ignite + Conductor)"], "fx": {"overload": 0.8}},
	"superconductor": {"t": "shock", "needs_all": ["chill_wave", "conductor"], "r": 1, "n": ["低温线圈", "Cryo Coil"], "d": ["晶格崩解的易伤再 +40%，范围扩大（需要寒流 + 导电）", "Lattice Break leaves threats 40% more exposed over a wider area (needs Cold Front + Conductor)"], "fx": {"supercon": 0.4}},
	"catalyst": {"t": "", "needs": ["ignite", "chill_wave", "conductor"], "r": 1, "n": ["催化剂", "Catalyst"], "d": ["所有元素反应伤害 +50%", "Every elemental reaction deals 50% more"], "fx": {"react": 0.5}},
	"magma_core": {"t": "burn", "needs_all": ["ignite", "timed_fuse"], "r": 1, "n": ["熔核", "Magma Core"], "d": ["被烧死的敌人必定爆燃（需要引燃 + 定时引信）", "Threats that burn to death always explode (needs Ignite + Timed Fuse)"], "fx": {"burnblast": 1.0, "burstdmg": 0.3}},
	# Archetype legendaries.
	"sun_forge": {"t": "burn", "lock": "p_legend", "needs": ["ignite"], "r": 2, "n": ["恒星熔炉", "Stellar Forge"], "d": ["灼烧伤害 ×2，每次命中直接叠满层数", "Burn damage ×2, every hit applies full stacks"], "fx": {"burnpow": 1.0, "burnfull": 1.0}},
	"absolute_zero": {"t": "frost", "lock": "p_legend", "needs": ["chill_wave"], "r": 2, "n": ["绝对零度", "Absolute Zero"], "d": ["命中直接冻结 0.6 秒（精英与巨型威胁除外），对冻结敌人伤害 +50%", "Hits freeze for 0.6 s outright (not elites or colossal threats), damage to frozen +50%"], "fx": {"flashfreeze": 0.6, "vsfrozen": 0.5}},
	"thunderstorm": {"t": "shock", "lock": "p_legend", "needs": ["conductor", "arc"], "r": 2, "n": ["雷暴", "Thunderstorm"], "d": ["每 1.5 秒随机落下 3 道雷，每道造成每秒伤害的 40%", "Every 1.5 s, 3 bolts strike at random for 40% of your damage per second"], "fx": {"storm": 3}},
	"matrix": {"t": "", "r": 2, "lock": "p_legend", "n": ["协议矩阵", "Protocol Matrix"], "d": ["每持有一张协议卡，伤害 +6%", "Damage +6% for every protocol card you hold"], "fx": {"per_card": 0.06}},
	"supernova": {"t": "blast", "r": 2, "lock": "p_legend", "n": ["超新星", "Supernova"], "d": ["击毁敌人必定引爆，波及伤害翻倍", "Every kill detonates, and the blast hits twice as hard"], "fx": {"burst": 1.0, "burstdmg": 1.0}},
	"singularity": {"t": "", "r": 2, "lock": "p_legend", "n": ["奇点", "Singularity"], "d": ["大招结束后返还 40% 充能", "Each ultimate refunds 40% of its charge"], "fx": {"ultrefund": 0.4}},
	"last_light": {"t": "", "r": 2, "lock": "p_legend", "n": ["最后的光", "Last Light"], "d": ["每章一次：防线将被突破时恢复到 50%", "Once per chapter, a breach is stopped and the defense recovers to 50%"], "fx": {"phoenix": 1.0}},
	"golden_age": {"t": "", "r": 2, "lock": "p_legend", "n": ["黄金时代", "Golden Age"], "d": ["资金收益 ×2，升级价格 +30%", "Funds earned ×2, upgrade prices +30%"], "fx": {"cash": 1.0, "cost": 0.3}},
	"lens": {"t": "cull", "r": 2, "lock": "p_legend", "n": ["引力透镜", "Gravitational Lens"], "d": ["暴击率 +20%，暴击伤害 +100%", "Critical chance +20%, critical damage +100%"], "fx": {"crit": 0.2, "critx": 1.0}},
}

# Builds: every copy of a card counts toward its build; 3 / 6 / 9 copies change how the mechanic works.
# Cards without a build ("t": "") are general support and fit any run.
const TAG_ORDER: Array[String] = ["burn", "frost", "shock", "blast", "cull"]
const TAGS: Dictionary = {
	"burn": {"n": ["燃烧", "BURN"], "tiers": [
		{"at": 3, "d": ["燃烧中的敌人死亡时，火焰蔓延到附近 1 个敌人", "Burning threats spread their fire to 1 neighbour when they die"], "fx": {"spread": 1}},
		{"at": 6, "d": ["被烧死的敌人爆燃，波及附近", "Threats that burn to death explode"], "fx": {"burnblast": 1.0}},
		{"at": 9, "d": ["灼烧伤害 ×2", "Burn damage ×2"], "fx": {"burnpow": 1.0}}]},
	"frost": {"n": ["冰霜", "FROST"], "tiers": [
		{"at": 3, "d": ["冻结时间 +0.5 秒，每层减速 +3%", "Freezes last 0.5 s longer, each stack slows 3% more"], "fx": {"freezetime": 0.5, "chillpow": 0.03}},
		{"at": 6, "d": ["冻结的敌人死亡时迸出冰棱；巨型威胁叠满冰层时冰裂，受到一次重击", "Frozen threats burst into ice spikes; a colossal threat with full ice marks cracks for one heavy hit"], "fx": {"shatter": 1.0}},
		{"at": 9, "d": ["对冻结敌人伤害再 +100%", "Damage to frozen threats another +100%"], "fx": {"vsfrozen": 1.0}}]},
	"shock": {"n": ["雷电", "SHOCK"], "tiers": [
		{"at": 3, "d": ["电弧概率 +10%", "Arc chance +10%"], "fx": {"zap": 0.1}},
		{"at": 6, "d": ["被电弧击中的敌人 3 秒内受到伤害 +20%", "Threats struck by an arc take 20% more damage for 3 s"], "fx": {"shocked": 0.2}},
		{"at": 9, "d": ["每 1.5 秒落下 2 道雷，巨型威胁在场时一半劈向它", "Every 1.5 s, 2 bolts strike; with a colossal threat present, half of them hit it"], "fx": {"storm": 2}}]},
	"blast": {"n": ["爆破", "BLAST"], "tiers": [
		{"at": 3, "d": ["引爆概率 +10%", "Detonation chance +10%"], "fx": {"burst": 0.1}},
		{"at": 6, "d": ["爆炸范围 +40%、伤害 +50%，并会波及巨型威胁", "Blast radius +40%, damage +50%, and blasts also hit colossal threats"], "fx": {"burstrad": 0.4, "burstdmg": 0.5, "burstboss": 1.0}},
		{"at": 9, "d": ["爆炸伤害再 +100%", "Blast damage another +100%"], "fx": {"burstdmg": 1.0}}]},
	"cull": {"n": ["处决", "CULL"], "tiers": [
		{"at": 3, "d": ["斩杀线 +5%", "Cull line +5%"], "fx": {"cull": 0.05}},
		{"at": 6, "d": ["暴击时斩杀线翻倍；巨型威胁低于 20% 时受到伤害 +50%", "Critical hits double the cull line; colossal threats below 20% take 50% more"], "fx": {"critcull": 1.0, "execute": 0.5}},
		{"at": 9, "d": ["斩杀线再 +10%；巨型威胁残血增伤再 +100%", "Cull line another +10%; colossal threats below 20% take another 100% more"], "fx": {"cull": 0.1, "execute": 1.0}}]},
}
# Elemental reactions: a threat carrying one element that is hit by another reacts, and both are spent.
# Fire comes from Ignite, ice from Cold Front, charge from arcs. Explosions react with each of them too.
const ELEMENTS: Dictionary = {"burn": ["火", "Fire"], "frost": ["冰", "Ice"], "shock": ["雷", "Volt"]}
const REACTIONS: Dictionary = {
	"vaporize": {"pair": ["burn", "frost"], "n": ["相变", "PHASE SHIFT"], "d": ["火 + 冰：骤冷骤热，剩余灼烧一次爆发，单体约 3 倍伤害", "Fire + Ice: sudden heat on frozen matter, the remaining burn erupts for about triple damage"]},
	"overload": {"pair": ["burn", "shock"], "n": ["等离子爆", "PLASMA BURST"], "d": ["火 + 雷：电离成等离子体炸开，伤及周围并把敌人击退", "Fire + Volt: the threat ionises and bursts, hitting the area and knocking threats back"]},
	"superconduct": {"pair": ["frost", "shock"], "n": ["晶格崩解", "LATTICE BREAK"], "d": ["冰 + 雷：冻结的晶格被电流击穿，目标和周围敌人 4 秒内受到伤害 +40%", "Ice + Volt: current cracks the frozen lattice; the threat and its neighbours take 40% more damage for 4 s"]},
	"flashfire": {"pair": ["blast", "burn"], "n": ["爆燃", "FLASHFIRE"], "d": ["爆炸 + 火：点燃被波及的敌人，爆炸伤害 +50%", "Blast + Fire: the blast ignites what it hits and deals 50% more"]},
	"fracture": {"pair": ["blast", "frost"], "n": ["冰爆", "CRYO BLAST"], "d": ["爆炸 + 冰：冻住或减速的敌人受到双倍爆炸伤害", "Blast + Ice: chilled or frozen threats take double blast damage"]},
	"pulse": {"pair": ["blast", "shock"], "n": ["电磁脉冲", "EMP"], "d": ["爆炸 + 雷：带电的敌人和周围一起僵直 0.8 秒", "Blast + Volt: charged threats and their neighbours are stunned for 0.8 s"]},
}

const RESONANCE: float = 0.015  # damage per card held
const EVOLVE_AT: int = 3  # the third copy evolves a card: it counts as four and leaves the pool
const SYNERGY_WEIGHT: float = 0.3  # each held copy of a build makes that build's cards this much likelier
const GENERAL_WEIGHT: float = 0.6  # general support cards come up less than build cards
const KEY_WEIGHT: float = 1.6  # a build you have not opened yet offers its key card more often

# Route forks before waves 3, 6 and 9: the route shapes that wave and its reward draft.
const FORK_WAVES: Array[int] = [3, 6, 9]
const ROUTES: Dictionary = {
	"elite": {"min_stage": 1, "n": ["精英猎场", "Elite Hunt"], "w": ["本波精英敌人成群出现", "Elites swarm this wave"], "g": ["波末抽取不含普通卡", "Reward: a draft with no common cards"], "fx": {"elite_every": 3}, "reward": "rare"},
	"vault": {"n": ["宝库", "Vault"], "w": ["本波击毁收益 ×2.5", "Kills pay ×2.5 this wave"], "g": ["波末协议三选一", "Reward: a protocol draft"], "fx": {"cash": 1.5}, "reward": "normal"},
	"anomaly": {"n": ["异变", "Anomaly"], "w": ["本波敌群生命 +60%，速度 +20%", "Threat HP +60% and speed +20% this wave"], "g": ["波末四选一，必含一张传奇", "Reward: four cards, one of them legendary"], "fx": {"hp": 0.6, "speed": 0.2}, "reward": "legend"},
	"twin": {"n": ["双星", "Twin Stars"], "w": ["本波敌群生命 +30%", "Threat HP +30% this wave"], "g": ["波末从四张里拿走两张", "Reward: take two of four cards"], "fx": {"hp": 0.3}, "reward": "twin"},
	"supply": {"n": ["补给站", "Supply Depot"], "w": ["本波敌群生命 -25%", "Threat HP -25% this wave"], "g": ["波末三选一，并多 1 次刷新", "Reward: a draft and one extra reroll"], "fx": {"hp": -0.25}, "reward": "supply"},
}
# Random events on the other waves of a space chapter.
const EVENT_CHANCE: float = 0.35
const EVENTS: Dictionary = {
	"gold_rush": {"n": ["金色潮汐", "Gold Rush"], "d": ["本波资金收益 ×2", "Funds earned ×2 this wave"], "fx": {"cash": 1.0}},
	"meteor": {"n": ["流星雨", "Meteor Shower"], "d": ["本波敌人速度 +30%，资金 +50%", "Threats move 30% faster and pay 50% more this wave"], "fx": {"speed": 0.3, "cash": 0.5}},
	"elite_raid": {"min_stage": 1, "n": ["精英突袭", "Elite Raid"], "d": ["本波精英敌人翻倍", "Twice as many elites this wave"], "fx": {"elite_every": 4}},
	"eclipse": {"n": ["日食", "Eclipse"], "d": ["本波暴击率 +20%", "Critical chance +20% this wave"], "fx": {"crit": 0.2}},
	"surge": {"n": ["能量涌动", "Power Surge"], "d": ["本波大招充能 ×2", "Ultimate charges twice as fast this wave"], "fx": {"ult": 1.0}},
	"swarm": {"n": ["虫群", "Swarm"], "d": ["本波敌群生命 -30%，速度 +25%", "Threat HP -30% and speed +25% this wave"], "fx": {"hp": -0.3, "speed": 0.25}},
}

# Star chart: positions are in a 1600 x 900 canvas. Cost in afterglow.
const NODES: Dictionary = {
	"core": {"p": Vector2(800, 450), "c": 0, "req": [], "n": ["余烬核心", "Ember Core"], "d": ["一切从这里开始", "Where every light begins"], "fx": {}},
	"f_dmg1": {"p": Vector2(640, 330), "c": 6, "req": ["core"], "n": ["火力 I", "Firepower I"], "d": ["伤害 +10%", "Damage +10%"], "fx": {"dmg": 0.1}},
	"f_crit": {"p": Vector2(540, 380), "c": 12, "req": ["f_dmg1"], "n": ["瞄准学", "Ballistics"], "d": ["暴击率 +5%", "Critical chance +5%"], "fx": {"crit": 0.05}},
	"f_dmg2": {"p": Vector2(560, 250), "c": 16, "req": ["f_dmg1"], "n": ["火力 II", "Firepower II"], "d": ["伤害 +15%", "Damage +15%"], "fx": {"dmg": 0.15}},
	"f_start": {"p": Vector2(450, 230), "c": 30, "req": ["f_dmg2"], "n": ["预装弹头", "Primed Warheads"], "d": ["开局弹头伤害 Lv.5", "Start with Warhead Damage Lv.5"], "fx": {"start_damage": 5}},
	"f_dmg3": {"p": Vector2(470, 140), "c": 40, "req": ["f_dmg2"], "n": ["火力 III", "Firepower III"], "d": ["伤害 +25%", "Damage +25%"], "fx": {"dmg": 0.25}},
	"e_cash": {"p": Vector2(960, 330), "c": 6, "req": ["core"], "n": ["启动资金", "Seed Funds"], "d": ["每局开局 +$120", "Start each campaign with $120"], "fx": {"start_cash": 120}},
	"e_auto": {"p": Vector2(1060, 380), "c": 20, "req": ["e_cash"], "n": ["早期自动化", "Early Automation"], "d": ["自动防御从第 3 波开放", "Auto defense opens from wave 3"], "fx": {"early_auto": 1}},
	"e_eco": {"p": Vector2(1040, 250), "c": 16, "req": ["e_cash"], "n": ["战争经济", "War Economy"], "d": ["资金收益 +10%", "Funds earned +10%"], "fx": {"cash": 0.1}},
	"e_turret": {"p": Vector2(1150, 230), "c": 30, "req": ["e_eco"], "n": ["遗留炮塔", "Legacy Turrets"], "d": ["开局自带 4 座炮塔", "Start with 4 turrets"], "fx": {"start_turrets": 4}},
	"e_cost": {"p": Vector2(1130, 140), "c": 40, "req": ["e_eco"], "n": ["采购网络", "Supply Network"], "d": ["升级价格 -8%", "Upgrade prices -8%"], "fx": {"cost": -0.08}},
	"p_reroll": {"p": Vector2(640, 570), "c": 10, "req": ["core"], "n": ["重新抽取", "Reroll"], "d": ["每章 1 次刷新协议", "One protocol reroll per chapter"], "fx": {"rerolls": 1}},
	"p_rare": {"p": Vector2(540, 520), "c": 20, "req": ["p_reroll"], "n": ["稀有信号", "Rare Signal"], "d": ["稀有与传奇协议更常出现", "Rare and legendary protocols appear more often"], "fx": {"rare": 1.0}},
	"p_legend": {"p": Vector2(560, 650), "c": 30, "req": ["p_reroll"], "n": ["传奇协议", "Legendary Protocols"], "d": ["解锁 6 张传奇协议卡", "Unlock the six legendary protocols"], "fx": {}},
	"p_open": {"p": Vector2(450, 670), "c": 24, "req": ["p_legend"], "n": ["开局协议", "Opening Protocol"], "d": ["战役开始时先抽一次协议", "Draft a protocol as the campaign begins"], "fx": {"open_draft": 1}},
	"p_four": {"p": Vector2(470, 760), "c": 50, "req": ["p_legend"], "n": ["第四选项", "Fourth Option"], "d": ["每次抽取多出一张可选", "Every draft offers one more card"], "fx": {"choices": 1}},
	"u_charge": {"p": Vector2(960, 570), "c": 8, "req": ["core"], "n": ["充能 I", "Charge I"], "d": ["大招充能速度 +15%", "Ultimate charges 15% faster"], "fx": {"ult": 0.15}},
	"u_warm": {"p": Vector2(1060, 520), "c": 20, "req": ["u_charge"], "n": ["余温", "Afterheat"], "d": ["每章开始时大招已充能 30%", "Each chapter starts with 30% ultimate charge"], "fx": {"warm_ult": 0.3}},
	"u_time": {"p": Vector2(1040, 650), "c": 24, "req": ["u_charge"], "n": ["拦截窗口", "Interception Window"], "d": ["巨型威胁的撞击倒计时 +10%", "Colossal threats take 10% longer to impact"], "fx": {"bosstime": 0.1}},
	"u_charge2": {"p": Vector2(1150, 670), "c": 36, "req": ["u_time"], "n": ["充能 II", "Charge II"], "d": ["大招充能速度 +25%", "Ultimate charges 25% faster"], "fx": {"ult": 0.25}},
	"a_glow1": {"p": Vector2(800, 690), "c": 20, "req": ["core"], "n": ["余晖收集", "Afterglow Harvest"], "d": ["余晖收益 +15%", "Afterglow earned +15%"], "fx": {"afterglow": 0.15}},
	"a_glow2": {"p": Vector2(800, 790), "c": 60, "req": ["a_glow1"], "n": ["恒星余晖", "Stellar Afterglow"], "d": ["余晖收益 +25%", "Afterglow earned +25%"], "fx": {"afterglow": 0.25}},
}

const DOOM: Array = [
	{"n": ["敌群生命 +30%", "Threat HP +30%"], "fx": {"hp": 0.3}},
	{"n": ["巨型威胁撞击倒计时 -15%", "Colossal threats impact 15% sooner"], "fx": {"bosstime": -0.15}},
	{"n": ["资金收益 -15%", "Funds earned -15%"], "fx": {"cash": -0.15}},
	{"n": ["防线所受伤害 +40%", "Defense takes 40% more damage"], "fx": {"breach": 0.4}},
	{"n": ["巨型威胁生命 +50%", "Colossal threat HP +50%"], "fx": {"bosshp": 0.5}},
	{"n": ["敌群速度 +15%", "Threats move 15% faster"], "fx": {"speed": 0.15}},
	{"n": ["敌群生命再 +40%", "Threat HP another +40%"], "fx": {"hp": 0.4}},
	{"n": ["升级价格 +20%", "Upgrade prices +20%"], "fx": {"cost": 0.2}},
	{"n": ["巨型威胁技能更频繁", "Colossal threats use skills more often"], "fx": {"skillcd": -0.3}},
	{"n": ["敌群与巨型威胁生命再 +60%", "Threat and colossal threat HP another +60%"], "fx": {"hp": 0.6, "bosshp": 0.6}},
]
const MAX_DOOM: int = 10
const AFTERGLOW_PER_DOOM: float = 0.35
const VICTORY_AFTERGLOW: int = 20

# --- run state (saved with the campaign) ---
var held: Array[String] = []
var offer: Array[String] = []
var doom: int = 0
var rerolls_left: int = 0
var phoenix_used: bool = false
var drafted: Array[String] = []
var picks_left: int = 0  # cards still to take from the current offer (Twin Stars takes two)
var fork: Array[String] = []  # route ids on offer, empty when no fork is open
var route: String = ""  # route chosen for route_wave; its reward draft opens when that wave ends
var route_wave: int = 0
var wave_effect: String = ""  # route or event id shaping the current wave
var wave_fx: Dictionary = {}
# Star chart owned for this run (copied from the meta file when the run starts).
var nodes: Array[String] = ["core"]
var cache: Dictionary = {}
var statuses_on: bool = false  # refreshed by rebuild()

func reset(owned_nodes: Array, doom_level: int) -> void:
	held.clear()
	offer.clear()
	nodes.assign(owned_nodes)
	if not "core" in nodes:
		nodes.append("core")
	doom = clampi(doom_level, 0, MAX_DOOM)
	phoenix_used = false
	drafted.clear()
	picks_left = 0
	fork.clear()
	route = ""
	route_wave = 0
	wave_effect = ""
	wave_fx = {}
	cache.clear()
	rerolls_left = int(fx("rerolls"))

func rebuild() -> void:
	# Fold every source into one table so the hot formulas only do a lookup.
	cache.clear()
	for id in held:
		if CARDS.has(id):
			add(CARDS[id].fx)
	for id in CARDS:
		if copies(id) >= EVOLVE_AT:
			add(CARDS[id].fx)
	for tag in TAG_ORDER:
		for tier in TAGS[tag].tiers:
			if tag_count(tag) >= int(tier.at):
				add(tier.fx)
	add(wave_fx)
	for id in nodes:
		if NODES.has(id):
			add(NODES[id].fx)
	for i in range(mini(doom, DOOM.size())):
		add(DOOM[i].fx)
	var per_card: float = float(cache.get("per_card", 0.0))
	if per_card > 0.0:
		cache["dmg_x"] = float(cache.get("dmg_x", 1.0)) * (1.0 + per_card * held.size())
	# Resonance: each card held adds a little firepower, so more of a run's strength is chosen, not bought.
	cache["dmg_x"] = float(cache.get("dmg_x", 1.0)) * (1.0 + RESONANCE * held.size())
	# A marker keeps the table non-empty, so a run with no cards is not rebuilt on every lookup.
	cache["#"] = 1.0
	# Hot-path switch: without any of these, hits skip the status work entirely.
	statuses_on = false
	for key in ["burn", "chill", "zap", "chain", "cull", "storm", "burst"]:
		if float(cache.get(key, 0.0)) > 0.0:
			statuses_on = true

func add(effects: Dictionary) -> void:
	for key in effects:
		var value: float = float(effects[key])
		if key in MULTIPLY:
			cache[key + "_x"] = float(cache.get(key + "_x", 1.0)) * (1.0 + value)
		else:
			cache[key] = float(cache.get(key, 0.0)) + value

func any_status() -> bool:
	if cache.is_empty():
		rebuild()
	return statuses_on

func fx(key: String) -> float:
	if cache.is_empty():
		rebuild()
	return float(cache.get(key, 0.0))

func mult(key: String) -> float:
	# Multiplier keys (dmg, rate, cash...) and plain additive ones (cost, breach, hp...)
	# both come back as a factor around 1.
	if cache.is_empty():
		rebuild()
	if key in MULTIPLY:
		return float(cache.get(key + "_x", 1.0))
	return maxf(0.05, 1.0 + float(cache.get(key, 0.0)))

static func node_shown(id: String) -> bool:
	# Without drafts, the star chart's protocol branch has nothing to improve.
	return ROGUELITE or not id.begins_with("p_")

func copies(id: String) -> int:
	return held.count(id)

func tag_count(tag: String) -> int:
	# An evolved card counts as one more copy.
	var n: int = 0
	for id in CARDS:
		if str(CARDS[id].t) == tag:
			var c: int = copies(id)
			n += c + (1 if c >= EVOLVE_AT else 0)
	return n

func tier_of(tag: String, count: int = -1) -> int:
	var n: int = tag_count(tag) if count < 0 else count
	var tier: int = 0
	for t in TAGS[tag].tiers:
		if n >= int(t.at):
			tier += 1
	return tier

func pool() -> Array[String]:
	var ids: Array[String] = []
	for id in CARDS:
		var lock: String = str(CARDS[id].get("lock", ""))
		if (lock == "" or lock in nodes) and copies(id) < EVOLVE_AT and unlocked(id):
			ids.append(id)
	return ids

func unlocked(id: String) -> bool:
	# Support cards wait for their build's key card ("needs": any of, "needs_all": every one).
	var any_of: Array = CARDS[id].get("needs", [])
	if not any_of.is_empty() and not any_of.any(func(n): return n in held):
		return false
	var all_of: Array = CARDS[id].get("needs_all", [])
	return all_of.all(func(n): return n in held)

func weight(id: String, weights: Array[float]) -> float:
	# Cards of tags you already run come up more often, so builds can form.
	var tag: String = str(CARDS[id].t)
	var bias: float = GENERAL_WEIGHT
	if tag != "":
		var held_in_tag: int = tag_count(tag)
		bias = 1.0 + SYNERGY_WEIGHT * minf(6.0, float(held_in_tag))
		if bool(CARDS[id].get("key", false)) and held_in_tag == 0:
			bias *= KEY_WEIGHT
	return weights[int(CARDS[id].r)] * bias

func draw(rng: RandomNumberGenerator, quality: String = "normal") -> Array[String]:
	# quality: normal, rare (no commons), legend (four cards, one legendary), twin (four cards, take two).
	var choices: int = 3 + int(fx("choices")) + (1 if quality in ["legend", "twin"] else 0)
	var weights: Array[float] = RARITY_WEIGHT.duplicate()
	var rare: float = fx("rare")
	weights[1] *= 1.0 + rare
	weights[2] *= 1.0 + rare * 2.0
	if quality == "rare":
		weights[0] = 0.0
		weights[2] *= 2.0
	var candidates: Array[String] = pool()
	if quality == "rare":
		candidates.assign(candidates.filter(func(id): return int(CARDS[id].r) > 0))
	offer.clear()
	if quality == "legend":
		var legends: Array[String] = []
		legends.assign(candidates.filter(func(id): return int(CARDS[id].r) == 2))
		if legends.is_empty():
			legends.assign(candidates.filter(func(id): return int(CARDS[id].r) == 1))
		if not legends.is_empty():
			var first: String = legends[rng.randi() % legends.size()]
			offer.append(first)
			candidates.erase(first)
	while offer.size() < choices and not candidates.is_empty():
		var total: float = 0.0
		for id in candidates:
			total += weight(id, weights)
		var roll: float = rng.randf() * total
		var pick: String = candidates[0]
		for id in candidates:
			roll -= weight(id, weights)
			if roll <= 0.0:
				pick = id
				break
		offer.append(pick)
		candidates.erase(pick)
	picks_left = mini(2, offer.size()) if quality == "twin" else 1
	return offer

func take(id: String) -> bool:
	if not id in offer:
		return false
	held.append(id)
	picks_left -= 1
	if picks_left > 0:
		offer.erase(id)
	else:
		picks_left = 0
		offer.clear()
	cache.clear()
	return true

# --- routes and wave events ---

func fork_options(rng: RandomNumberGenerator, stage: int) -> Array[String]:
	var ids: Array[String] = []
	for id in ROUTES:
		if stage >= int(ROUTES[id].get("min_stage", 0)):
			ids.append(id)
	var count: int = 2 if fx("fork_minus") > 0.0 else 3
	var out: Array[String] = []
	while out.size() < count and not ids.is_empty():
		var pick: String = ids[rng.randi() % ids.size()]
		out.append(pick)
		ids.erase(pick)
	return out

func roll_event(rng: RandomNumberGenerator, stage: int) -> String:
	var ids: Array[String] = []
	for id in EVENTS:
		if stage >= int(EVENTS[id].get("min_stage", 0)):
			ids.append(id)
	return ids[rng.randi() % ids.size()] if not ids.is_empty() else ""

func set_wave(id: String, effects: Dictionary) -> void:
	wave_effect = id
	wave_fx = effects.duplicate()
	cache.clear()

func clear_wave() -> void:
	if wave_effect == "" and wave_fx.is_empty():
		return
	wave_effect = ""
	wave_fx = {}
	cache.clear()

func wave_spec() -> Dictionary:
	# The route or event shaping this wave, with its name and description pairs.
	if ROUTES.has(wave_effect):
		return {"n": ROUTES[wave_effect].n, "d": ROUTES[wave_effect].w}
	if EVENTS.has(wave_effect):
		return EVENTS[wave_effect]
	return {}

func reroll(rng: RandomNumberGenerator) -> bool:
	if rerolls_left <= 0 or offer.is_empty():
		return false
	rerolls_left -= 1
	draw(rng)
	return true

func new_chapter() -> void:
	rerolls_left = int(fx("rerolls"))
	phoenix_used = false

func afterglow_for_boss(stage: int) -> int:
	return int(round(2.0 * (stage + 1) * (1.0 + AFTERGLOW_PER_DOOM * doom) * mult("afterglow")))

func afterglow_for_victory() -> int:
	return int(round(VICTORY_AFTERGLOW * (1.0 + AFTERGLOW_PER_DOOM * doom) * mult("afterglow")))

func snapshot() -> Dictionary:
	return {"held": held.duplicate(), "offer": offer.duplicate(), "doom": doom, "rerolls_left": rerolls_left, "phoenix_used": phoenix_used, "drafted": drafted.duplicate(), "nodes": nodes.duplicate(), "picks_left": picks_left, "fork": fork.duplicate(), "route": route, "route_wave": route_wave, "wave_effect": wave_effect, "wave_fx": wave_fx.duplicate()}

func restore(data: Dictionary) -> void:
	held.clear()
	for id in data.get("held", []):
		if CARDS.has(str(id)):
			held.append(str(id))
	offer.clear()
	for id in data.get("offer", []):
		if CARDS.has(str(id)):
			offer.append(str(id))
	doom = clampi(int(data.get("doom", 0)), 0, MAX_DOOM)
	rerolls_left = int(data.get("rerolls_left", 0))
	phoenix_used = bool(data.get("phoenix_used", false))
	drafted.clear()
	for key in data.get("drafted", []):
		drafted.append(str(key))
	nodes.assign(["core"])
	for id in data.get("nodes", []):
		if NODES.has(str(id)) and not str(id) in nodes:
			nodes.append(str(id))
	picks_left = clampi(int(data.get("picks_left", 1 if not offer.is_empty() else 0)), 0, 2)
	fork.clear()
	for id in data.get("fork", []):
		if ROUTES.has(str(id)):
			fork.append(str(id))
	route = str(data.get("route", ""))
	if not ROUTES.has(route):
		route = ""
	route_wave = int(data.get("route_wave", 0))
	wave_effect = str(data.get("wave_effect", ""))
	wave_fx = {}
	var saved_fx: Variant = data.get("wave_fx", {})
	if saved_fx is Dictionary:
		for key in saved_fx:
			wave_fx[str(key)] = float(saved_fx[key])
	cache.clear()

static func text(pair: Array, language: String) -> String:
	# Like main.words(): Chinese and English as written, other languages via the catalogue.
	if language == "zh":
		return str(pair[0])
	if language == "en":
		return str(pair[1])
	var catalogue: Translation = TranslationServer.get_translation_object(TranslationServer.get_locale())
	return TranslationServer.translate(str(pair[0])) if catalogue != null and catalogue.get_message(str(pair[0])) != "" else str(pair[1])
