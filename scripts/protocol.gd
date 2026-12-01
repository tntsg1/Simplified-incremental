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
const RARITY_NAME: Array = [["普通", "COMMON"], ["稀有", "RARE"], ["传说级", "LEGENDARY"]]

# Keys that multiply (value adds to a ×1 base per copy, stacking multiplicatively).
const MULTIPLY: Array[String] = ["dmg", "rate", "cash", "bossdmg", "ult", "body", "cover", "afterglow"]

# Ladder (TODO 381): small numeric chips folded into their trunk. They are no longer bought or held;
# Growth.fold_mult / fold_sum apply them once the trunk reaches `at` (the level each chip used to need).
const FOLDED: Array = [
	{"id": "high_explosive", "trunk": "damage", "at": 5, "fx": {"dmg": 0.2}},
	{"id": "quick_load", "trunk": "reload", "at": 5, "fx": {"rate": 0.15}},
	{"id": "belt_feed", "trunk": "reload", "at": 15, "fx": {"rate": 0.1, "dmg": 0.06}},
	{"id": "volley", "trunk": "reload", "at": 25, "fx": {"rate": 0.25, "turret": 0.01}},
	{"id": "wide_fuse", "trunk": "area", "at": 3, "fx": {"cover": 0.25}},
	# Chapter 2 (TODO 388): the crit row's two numeric chips.
	{"id": "calibration", "trunk": "crit", "at": 3, "fx": {"crit": 0.08}},
	{"id": "killing_edge", "trunk": "crit", "at": 10, "fx": {"critx": 1.0}},
]

static func folded(id: String) -> bool:
	for e in FOLDED:
		if str(e.id) == id:
			return true
	return false

const CARDS: Dictionary = {
	# The machines' row of the Defense Circuit (tech_tree_data.gd, machines.gd).
	# Celestial row of the Defense Circuit (TODO 348): bought straight off the board, never drafted.
	"body_power": {"t": "", "r": 0, "lock": "circuit", "n": ["火力强化", "Firepower"], "d": ["所有已改装天体的武器伤害提高 50%", "Every converted body's weapon deals 50% more damage"], "fx": {"body": 0.5}},
	"body_rate": {"t": "", "r": 0, "lock": "circuit", "n": ["射速强化", "Fire Rate"], "d": ["所有已改装天体的武器射速提高 30%", "Every converted body's weapon fires 30% faster"], "fx": {"bodyrate": 0.3}},
	"body_reach": {"t": "", "r": 0, "lock": "circuit", "n": ["波及强化", "Reach"], "d": ["所有已改装天体每次攻击波及的目标数量增加 50%", "Every converted body reaches 50% more targets per attack"], "fx": {"bodycov": 0.5}},
	"body_power2": {"t": "", "r": 0, "lock": "circuit", "n": ["火力强化 II", "Firepower II"], "d": ["所有已改装天体的武器伤害再次提高 50%", "Every converted body's weapon deals another 50% more"], "fx": {"body": 0.5}},
	"body_rate2": {"t": "", "r": 0, "lock": "circuit", "n": ["射速强化 II", "Fire Rate II"], "d": ["所有已改装天体的武器射速再次提高 30%", "Every converted body's weapon fires another 30% faster"], "fx": {"bodyrate": 0.3}},
	"body_reach2": {"t": "", "r": 0, "lock": "circuit", "n": ["波及强化 II", "Reach II"], "d": ["所有已改装天体每次攻击波及的目标数量再次增加 50%", "Every converted body reaches another 50% more targets per attack"], "fx": {"bodycov": 0.5}},
	"body_salvo": {"t": "", "r": 0, "lock": "circuit", "n": ["协同齐射", "Joint Salvo"], "d": ["每隔 8 秒，所有已改装天体都会同时进行一次额外齐射", "Every 8 s, every converted body fires one extra volley together"], "fx": {"body_salvo": 1.0}},
	"rig_on_lever": {"t": "", "r": 0, "n": ["核心过载拉杆", "Core Lever"], "d": ["战斗中弹出拉杆：拉到底后 5 秒内全部武器射速翻倍", "A lever comes up in battle: hauled home, every gun fires twice as fast for 5 s"], "fx": {"rig_on_lever": 1.0}},
	"rig_on_cord": {"t": "", "r": 0, "n": ["手动飞轮", "Pull-Start Flywheel"], "d": ["飞轮超频 · 战场部署手动飞轮，拉升至目标转速并维持 10 秒，全武器射速 +50%", "A flywheel comes up in battle: pulled up to speed, every gun fires 50% faster for 10 s"], "fx": {"rig_on_cord": 1.0}},
	"rig_on_hammer": {"t": "", "r": 0, "n": ["重锤", "Wedge Hammer"], "d": ["重锤镇压 · 战场生成巨型战锤，落至底部凿开楔子时击退并定身全场敌人。巨型威胁被定身期间，撞击倒计时暂停。", "A hammer comes up in battle: drive the wedge home to knock everything back and pin it"], "fx": {"rig_on_hammer": 1.0}},
	"rig_on_knife": {"t": "", "r": 0, "n": ["铡刀", "Guillotine"], "d": ["铡刀断裂 · 战场生成巨型铡刀，落下后撕开一道裂隙，瞬间消灭接触的普通敌人，并削减 Boss 5% 生命值", "A guillotine comes up in battle: all its crack touches is removed; a colossus loses 5%"], "fx": {"rig_on_knife": 1.0}},
	"rig_on_core": {"t": "", "r": 0, "n": ["中微子捕获阱", "Neutrino Trap"], "d": ["中微子脉冲 · 核心周期性捕获异常中微子，按提示依次输入方向键（↑ ↓ ← →），触发核心脉冲，清除周围普通敌人。", "Now and then the core catches a strange neutrino: key in the code and it bursts, clearing the small threats around it"], "fx": {"rig_on_core": 1.0}},
	"rig_cd_lever": {"t": "", "r": 0, "n": ["棘爪拉杆", "Lever Pawl"], "d": ["拉杆强化 · 充能时间与冷却时间 -25%", "The lever charges and cools 25% faster"], "fx": {"rig_cd_lever": 0.25}},
	"rig_up_lever": {"t": "", "r": 0, "n": ["过载延时", "Long Overload"], "d": ["核心过载 · 持续时间 7 秒", "Core Overload lasts 7 s"], "fx": {"rig_up_lever": 2.0}},
	"rig_cd_cord": {"t": "", "r": 0, "n": ["轻量绳轮", "Light Pulley"], "d": ["飞轮强化 · 手动飞轮充能时间与冷却时间 -25%", "The flywheel charges and cools 25% faster"], "fx": {"rig_cd_cord": 0.25}},
	"rig_up_cord": {"t": "", "r": 0, "n": ["重型飞轮", "Heavy Flywheel"], "d": ["飞轮的射速加成提高到 +75%", "The flywheel fire rate bonus rises to +75%"], "fx": {"rig_up_cord": 0.25}},
	"rig_cd_hammer": {"t": "", "r": 0, "n": ["淬火重楔", "Tempered Wedge"], "d": ["重锤强化 · 重锤充能时间与冷却时间 -25%", "The hammer charges and cools 25% faster"], "fx": {"rig_cd_hammer": 0.25}},
	"rig_up_hammer": {"t": "", "r": 0, "n": ["重型锤头", "Weighted Head"], "d": ["重锤的定身上限提高到 3.5 秒", "The hammer pins for up to 3.5 s"], "fx": {"rig_up_hammer": 1.0}},
	"rig_cd_knife": {"t": "", "r": 0, "n": ["自动复位系统", "Auto Reset"], "d": ["铡刀充能时间与冷却时间 -25%", "The guillotine charges and cools 25% faster"], "fx": {"rig_cd_knife": 0.25}},
	"rig_up_knife": {"t": "", "r": 0, "n": ["合金刀口", "Alloy Edge"], "d": ["铡刀裂隙宽度 +50%", "The guillotine crack is 50% wider"], "fx": {"rig_up_knife": 0.5}},
	"high_explosive": {"t": "", "r": 0, "n": ["高爆装药", "High Explosive"], "d": ["伤害 +20%", "Damage +20%"], "fx": {"dmg": 0.2}},
	# Ladder (TODO 381): a big upgrade, bought straight off the board, that changes how the guns play.
	"twin_mount": {"t": "", "r": 1, "lock": "circuit", "units": 3.0, "ch": 1, "n": ["双联装", "Twin Mount"], "d": ["每座炮台一次打 2 发 · 伤害 +60%", "Every turret fires two rounds at a time, damage +60%"], "fx": {"dmg": 0.6, "twin": 1.0}},
	# Chapters 2-3 (TODO 388). "grants": key chips the upgrade powers with it (their status, the
	# reactions and the star chart's keystone still name them); "ch": its step on the ladder.
	"deadly_crit": {"t": "", "r": 1, "lock": "circuit", "units": 4.0, "ch": 2, "n": ["致命暴击", "Deadly Crits"], "d": ["暴击伤害 +200% · 暴击率 +5% · 伤害 +30%", "Critical damage +200%, critical chance +5%, damage +30%"], "fx": {"critx": 2.0, "crit": 0.05, "dmg": 0.3}},
	"arc_chain": {"t": "shock", "r": 1, "lock": "circuit", "units": 5.0, "ch": 2, "grants": ["conductor"], "n": ["连锁电弧", "Arc Chain"], "d": ["命中会放出电弧，在敌人之间跳 5 次 · 暴击时 40% 概率再打一道电弧 · 伤害 +30%", "Hits throw arcs that hop 5 times between threats; crits have a 40% chance to arc again; damage +30%"], "fx": {"zap": 0.1, "hops": 3, "arcdmg": 0.6, "chain": 0.4, "dmg": 0.3}},
	"detonation": {"t": "blast", "r": 1, "lock": "circuit", "units": 5.0, "ch": 3, "grants": ["timed_fuse"], "n": ["殉爆", "Detonation"], "d": ["被击毁的敌人一定会爆炸 · 爆炸伤害 +50%，范围 +40% · 伤害 +30%", "Every kill explodes; blasts hit 50% harder and reach 40% wider; damage +30%"], "fx": {"burst": 0.8, "burstdmg": 0.5, "burstrad": 0.4, "dmg": 0.3}},
	"rig_mx_cord": {"t": "", "r": 1, "lock": "circuit", "units": 3.0, "ch": 3, "n": ["飞轮全功率", "Flywheel Overdrive"], "d": ["飞轮射速加成提高到 +85% · 充能与冷却 -35% · 伤害 +30%", "The flywheel's fire rate bonus rises to +85%; it charges and cools 35% faster; damage +30%"], "fx": {"rig_cd_cord": 0.35, "rig_up_cord": 0.35, "dmg": 0.3}},
	# Combos (TODO 388): lit for free the moment both upgrades are held (tech_tree_data.gd COMBOS).
	"combo_blast": {"t": "blast", "r": 1, "lock": "circuit", "n": ["烈性连爆", "Volatile Chain"], "d": ["高爆弹头 + 殉爆 · 爆炸伤害再翻倍，范围 +30%", "High-Explosive + Detonation: blasts hit twice as hard again and reach 30% wider"], "fx": {"burstdmg": 1.0, "burstrad": 0.3}},
	"combo_storm": {"t": "shock", "r": 1, "lock": "circuit", "n": ["雷暴暴击", "Storm Crits"], "d": ["致命暴击 + 连锁电弧 · 电弧也会暴击", "Deadly Crits + Arc Chain: arcs can crit too"], "fx": {"arccrit": 1.0}},
	"combo_twin": {"t": "", "r": 1, "lock": "circuit", "n": ["双发必暴", "Double Tap"], "d": ["双联装 + 致命暴击 · 每两发里必有一发暴击", "Twin Mount + Deadly Crits: every second round is a critical hit"], "fx": {"twincrit": 1.0}},
	"hi_ex": {"t": "", "r": 1, "lock": "circuit", "units": 4.5, "ch": 1, "n": ["高爆弹头", "High-Explosive Warhead"], "d": ["命中会炸开，伤到旁边的敌人 · 覆盖范围 +50%，伤害 +40%", "Hits burst open and hurt the threats beside them, coverage +50%, damage +40%"], "fx": {"cover": 0.5, "dmg": 0.4}},
	"quick_load": {"t": "", "r": 0, "n": ["高速装填", "Quick Load"], "d": ["射速 +15%", "Fire rate +15%"], "fx": {"rate": 0.15}},
	"calibration": {"t": "cull", "r": 0, "n": ["弹道校正", "Sight Calibration"], "d": ["暴击率 +8%", "Critical chance +8%"], "fx": {"crit": 0.08}},
	"war_bonds": {"t": "", "r": 0, "n": ["战争债券", "War Bonds"], "d": ["资金获取效率 +20%", "Funds earned +20%"], "fx": {"cash": 0.2}},
	"bulk_order": {"t": "", "r": 0, "n": ["集中采购", "Bulk Order"], "d": ["升级价格 -12%", "Upgrade prices -12%"], "fx": {"cost": -0.12}},
	"armor_piercer": {"t": "cull", "r": 0, "n": ["穿甲弹头", "Armor Piercer"], "d": ["巨型威胁伤害 +30%", "Damage to colossal threats +30%"], "fx": {"bossdmg": 0.3}},
	"charge_cell": {"t": "", "r": 0, "n": ["高密度储能电池", "Charge Cell"], "d": ["终极技能充能速度 +25%", "Ultimate charges 25% faster"], "fx": {"ult": 0.25}},
	"reinforced": {"t": "", "r": 0, "n": ["结构强化", "Reinforced"], "d": ["防线承伤 -25%", "Defense takes 25% less damage"], "fx": {"breach": -0.25}},
	"turret_mesh": {"t": "", "r": 0, "n": ["炮台协同网络", "Turret Mesh"], "d": ["每部署 1 座炮台，全体系火力额外 +2%", "Each turret adds another 2% to total firepower"], "fx": {"turret": 0.02}},
	"resonance": {"t": "", "r": 0, "n": ["天体共振", "Body Resonance"], "d": ["已改造天体火力 +40%", "Converted bodies fire 40% harder"], "fx": {"body": 0.4}},
	"wide_fuse": {"t": "blast", "r": 0, "n": ["广域引信", "Wide Fuse"], "d": ["攻击覆盖范围扩大 25%", "Coverage +25%"], "fx": {"cover": 0.25}},
	"interest": {"t": "", "r": 0, "n": ["复利", "Compound Interest"], "d": ["资金生息 · 每波开始时，按现有资金的 4% 发放利息，最高为本波收益的 2 倍", "Each wave pays 4% interest on your funds (at most twice the wave's income)"], "fx": {"interest": 0.04}},
	"chain_reaction": {"t": "blast", "r": 1, "n": ["连爆", "Chain Reaction"], "d": ["击毁目标时有 25% 概率引发爆炸，对周围敌人造成范围伤害", "Kills have a 25% chance to detonate and hit nearby threats"], "fx": {"burst": 0.25}},
	"arc": {"t": "shock", "r": 1, "n": ["连锁电弧", "Arc"], "d": ["暴击弹射 · 暴击时有 30% 概率向最近的另一目标释放弹射攻击，造成原伤害的 50%", "Critical hits have a 30% chance to arc to the next target (50% damage)"], "fx": {"chain": 0.3}},
	"execution": {"t": "cull", "r": 1, "n": ["处决协议", "Execution"], "d": ["终结打击 · 巨型威胁生命值低于 20% 时，受到的伤害 ×2", "Colossal threats below 20% take double damage"], "fx": {"execute": 1.0}},
	"bounty": {"t": "", "r": 1, "n": ["猎首行动", "Bounty"], "d": ["精英单位击毁资金 ×3", "Elites pay three times as much"], "fx": {"elite": 2.0}},
	"opening_salvo": {"t": "", "r": 1, "n": ["先手", "Opening Salvo"], "d": ["巨型威胁登场时，立即获得 50% 终极技能充能", "When a colossal threat appears, your ultimate gains 50% charge"], "fx": {"ultboss": 0.5}},
	"glass_cannon": {"t": "", "r": 1, "n": ["玻璃大炮", "Glass Cannon"], "d": ["伤害 +50%，防线所受伤害 +50%", "Damage +50%, defense takes 50% more damage"], "fx": {"dmg": 0.5, "breach": 0.5}},
	"overclock": {"t": "", "r": 1, "n": ["极限超频", "Overclock"], "d": ["射速 +35% · 所有升级费用 +15%", "Fire rate +35%, upgrade prices +15%"], "fx": {"rate": 0.35, "cost": 0.15}},
	"killing_edge": {"t": "cull", "r": 1, "n": ["致命锋刃", "Killing Edge"], "d": ["暴击伤害 +100%", "Critical damage +100%"], "fx": {"critx": 1.0}},
	"time_dilation": {"t": "", "r": 1, "n": ["时间膨胀", "Time Dilation"], "d": ["巨型威胁撞击倒计时延长 25%", "Colossal threats take 25% longer to impact"], "fx": {"bosstime": 0.25}},
	"windfall": {"t": "", "r": 1, "n": ["意外之财", "Windfall"], "d": ["战时拨款 · 立即获得本波总收益 150% 的额外资金", "Gain 1.5 times this wave's full income right now"], "fx": {"windfall": 1.5}},
	"belt_feed": {"t": "", "r": 0, "n": ["弹链供弹", "Belt Feed"], "d": ["射速 +10% · 基础伤害 +6%", "Fire rate +10%, damage +6%"], "fx": {"rate": 0.1, "dmg": 0.06}},
	"capacitor": {"t": "", "r": 0, "n": ["电容矩阵", "Capacitor Bank"], "d": ["终极技能充能速度 +15%，伤害 +8%", "Ultimate charges 15% faster, damage +8%"], "fx": {"ult": 0.15, "dmg": 0.08}},
	"shield_array": {"t": "", "r": 0, "n": ["护盾阵列", "Shield Array"], "d": ["防线承伤 -15% · 巨型威胁撞击倒计时延长 5%", "Defense takes 15% less damage, colossal threats take 5% longer to impact"], "fx": {"breach": -0.15, "bosstime": 0.05}},
	"volley": {"t": "", "r": 1, "n": ["齐射指令", "Volley Order"], "d": ["射速 +25% · 每座已部署炮塔额外提供 1% 全体系火力加成", "Fire rate +25%, each turret adds another 1% to total firepower"], "fx": {"rate": 0.25, "turret": 0.01}},
	"surge_core": {"t": "", "r": 1, "n": ["能量涌流核心", "Surge Core"], "d": ["终极技能充能速度 +40%，巨型威胁出现时充能 25%", "Ultimate charges 40% faster and gains 25% when a colossal threat appears"], "fx": {"ult": 0.4, "ultboss": 0.25}},
	"counter_battery": {"t": "", "r": 1, "n": ["反击炮群", "Counter Battery"], "d": ["巨型威胁伤害 +25% · 防线承伤 -10%", "Damage to colossal threats +25%, defense takes 10% less damage"], "fx": {"bossdmg": 0.25, "breach": -0.1}},
	# Burn: hits set threats on fire; the fire spreads, bursts and finally doubles.
	"ignite": {"t": "burn", "key": true, "r": 0, "n": ["引燃", "Ignite"], "d": ["命中点燃敌人：3 秒内再造成本次伤害 45% 的灼烧，最多叠 3 层（巨型威胁可叠 6 层）", "Hits set threats on fire: 45% of the hit again over 3 s, stacking 3 times (6 on colossal threats)"], "fx": {"burn": 1.0}},
	"fuel": {"t": "burn", "needs": ["ignite"], "r": 0, "n": ["助燃剂", "Accelerant"], "d": ["灼烧伤害 +40%", "Burn damage +40%"], "fx": {"burnpow": 0.4}},
	"napalm": {"t": "burn", "needs": ["ignite"], "r": 0, "n": ["凝固燃烧剂", "Napalm"], "d": ["持续燃烧 · 灼烧持续时间 +50%，最大叠加层数 +2", "Burns last 50% longer and stack 2 more times"], "fx": {"burntime": 0.5, "burnstack": 2}},
	"wildfire": {"t": "burn", "needs": ["ignite"], "r": 1, "n": ["野火", "Wildfire"], "d": ["烈焰扩散 · 燃烧目标被击毁时，向附近 2 个敌人传播灼烧效果", "Burning threats spread their fire to 2 neighbours when they die"], "fx": {"spread": 2}},
	"searing": {"t": "burn", "needs": ["ignite"], "r": 1, "n": ["余烬烙印", "Searing"], "d": ["烈焰追击 · 对燃烧目标造成的伤害 +30%", "Damage to burning threats +30%"], "fx": {"vsburn": 0.3}},
	# Frost: hits slow, stacks freeze, frozen threats take more and can shatter.
	"chill_wave": {"t": "frost", "key": true, "r": 0, "n": ["寒流", "Cold Front"], "d": ["命中使敌人减速 12%，叠到 5 层冻结 1.5 秒；巨型威胁不会冻结，但每层冰让它的撞击倒计时慢 8%", "Hits slow threats 12%; five stacks freeze them for 1.5 s. Colossal threats never freeze, but each ice mark slows their countdown by 8%"], "fx": {"chill": 1.0}},
	"deep_freeze": {"t": "frost", "needs": ["chill_wave"], "r": 0, "n": ["极寒深冻", "Deep Freeze"], "d": ["冻结持续时间 +1 秒", "Freezes last 1 s longer"], "fx": {"freezetime": 1.0}},
	"brittle": {"t": "frost", "needs": ["chill_wave"], "r": 0, "n": ["装甲脆化", "Brittle"], "d": ["寒冰破甲 · 对冻结目标造成的伤害 +40%", "Damage to frozen threats +40%"], "fx": {"vsfrozen": 0.4}},
	"permafrost": {"t": "frost", "needs": ["chill_wave"], "r": 1, "n": ["永冻层", "Permafrost"], "d": ["单层减速效果 +6% · 触发冻结所需层数 -1", "Each stack slows 6% more; one stack fewer to freeze"], "fx": {"chillpow": 0.06, "freezeat": -1}},
	"shatter": {"t": "frost", "needs": ["chill_wave"], "r": 1, "n": ["寒冰棱刺", "Ice Spikes"], "d": ["冰棱溅射 · 击毁冻结目标时释放冰棱，最多对周围 5 个敌人造成伤害", "Frozen threats burst into ice spikes on death, hitting 5 neighbours"], "fx": {"shatter": 1.0}},
	# Shock: hits throw arcs that hop between threats; shocked threats take more.
	"conductor": {"t": "shock", "key": true, "r": 0, "n": ["导电", "Conductor"], "d": ["命中 20% 概率放出电弧，在敌人间跳跃 2 次（60% 伤害）", "Hits have a 20% chance to throw an arc that hops twice between threats (60% damage)"], "fx": {"zap": 0.2}},
	"high_voltage": {"t": "shock", "needs": ["conductor", "arc"], "r": 0, "n": ["高压", "High Voltage"], "d": ["电弧伤害 +50%", "Arc damage +50%"], "fx": {"arcdmg": 0.5}},
	"relay": {"t": "shock", "needs": ["conductor", "arc"], "r": 0, "n": ["跃迁传导", "Relay Coil"], "d": ["电弧弹射次数 +2", "Arcs hop 2 more times"], "fx": {"hops": 2}},
	"static_field": {"t": "shock", "needs": ["conductor", "arc"], "r": 1, "n": ["静电场", "Static Field"], "d": ["电弧侵蚀 · 电弧命中后施加易伤效果，持续 3 秒，受到伤害 +25%", "Threats struck by an arc take 25% more damage for 3 s"], "fx": {"shocked": 0.25}},
	# Blast: kills detonate.
	"timed_fuse": {"t": "blast", "key": true, "r": 0, "n": ["定时引信", "Timed Fuse"], "d": ["击毁目标时有 20% 概率触发爆炸，对附近最多 4 个敌人造成范围伤害", "Kills have a 20% chance to detonate and hit 4 neighbours"], "fx": {"burst": 0.2}},
	"blast_cap": {"t": "blast", "needs": ["timed_fuse", "chain_reaction", "supernova"], "r": 0, "n": ["高能炸药", "Blasting Cap"], "d": ["爆炸伤害 +50%", "Blast damage +50%"], "fx": {"burstdmg": 0.5}},
	"sympathetic": {"t": "blast", "needs": ["timed_fuse", "chain_reaction", "supernova"], "r": 1, "n": ["连锁殉爆", "Sympathetic Detonation"], "d": ["连锁引爆 · 爆炸范围 +40%，引爆概率 +10%", "Blast radius +40%, detonation chance +10%"], "fx": {"burstrad": 0.4, "burst": 0.1}},
	# Cull: weakened threats are finished outright.
	"cull_line": {"t": "cull", "key": true, "r": 0, "n": ["致命处决", "Cull Line"], "d": ["处决 · 普通敌人生命值低于 10% 时立即击毁，对巨型威胁无效", "Threats below 10% HP are destroyed outright (not colossal threats)"], "fx": {"cull": 0.1}},
	"headhunter": {"t": "cull", "needs": ["cull_line"], "r": 1, "n": ["悬赏处决", "Headhunter"], "d": ["处决悬赏 · 每次成功斩杀目标，额外结算 1 次击毁奖金", "Every cull pays one more kill's worth of funds"], "fx": {"cullcash": 1.0}},
	# Reactions: two elements on one threat react. These cards strengthen a reaction.
	"thermal_shock": {"t": "frost", "needs_all": ["ignite", "chill_wave"], "r": 1, "n": ["相变驱动核心", "Phase Engine"], "d": ["相变强化 · 相变反应伤害 ×2 · 前置条件：「引燃」+「寒流」", "Phase Shift deals double (needs Ignite + Cold Front)"], "fx": {"vapor": 1.0}},
	"overload_core": {"t": "shock", "needs_all": ["ignite", "conductor"], "r": 1, "n": ["等离子反应核心", "Plasma Core"], "d": ["等离子爆裂强化 · 爆炸伤害 +80%，击退距离提升 · 需要「引燃」与「导电」", "Plasma Burst deals 80% more and knocks back further (needs Ignite + Conductor)"], "fx": {"overload": 0.8}},
	"superconductor": {"t": "shock", "needs_all": ["chill_wave", "conductor"], "r": 1, "n": ["低温线圈", "Cryo Coil"], "d": ["晶格崩解强化 · 易伤效果额外 +40%，影响范围扩大 · 需要「寒流」与「导电」", "Lattice Break leaves threats 40% more exposed over a wider area (needs Cold Front + Conductor)"], "fx": {"supercon": 0.4}},
	"catalyst": {"t": "", "needs": ["ignite", "chill_wave", "conductor"], "r": 1, "n": ["催化剂", "Catalyst"], "d": ["所有元素反应造成的伤害 +50%", "Every elemental reaction deals 50% more"], "fx": {"react": 0.5}},
	"magma_core": {"t": "burn", "needs_all": ["ignite", "timed_fuse"], "r": 1, "n": ["熔核反应", "Magma Core"], "d": ["烈焰殉爆 · 被灼烧效果击毁的敌人必定发生爆燃。需要「引燃」与「定时引信」", "Threats that burn to death always explode (needs Ignite + Timed Fuse)"], "fx": {"burnblast": 1.0, "burstdmg": 0.3}},
	# Archetype legendaries.
	"sun_forge": {"t": "burn", "lock": "p_legend", "needs": ["ignite"], "r": 2, "n": ["恒星熔炉", "Stellar Forge"], "d": ["极限燃烧 · 灼烧伤害 ×2，命中时立即叠满灼烧层数", "Burn damage ×2, every hit applies full stacks"], "fx": {"burnpow": 1.0, "burnfull": 1.0}},
	"absolute_zero": {"t": "frost", "lock": "p_legend", "needs": ["chill_wave"], "r": 2, "n": ["绝对零度", "Absolute Zero"], "d": ["命中直接冻结 0.6 秒（精英与巨型威胁除外），对冻结敌人伤害 +50%", "Hits freeze for 0.6 s outright (not elites or colossal threats), damage to frozen +50%"], "fx": {"flashfreeze": 0.6, "vsfrozen": 0.5}},
	"thunderstorm": {"t": "shock", "lock": "p_legend", "needs": ["conductor", "arc"], "r": 2, "n": ["雷暴", "Thunderstorm"], "d": ["雷暴轰击 · 每 1.5 秒随机降下 3 道落雷，每道造成相当于每秒伤害 40% 的伤害。", "Every 1.5 s, 3 bolts strike at random for 40% of your damage per second"], "fx": {"storm": 3}},
	"matrix": {"t": "", "r": 2, "lock": "p_legend", "n": ["协议矩阵", "Protocol Matrix"], "d": ["协议协同 · 每持有 1 张协议，伤害提高 6%", "Damage +6% for every protocol card you hold"], "fx": {"per_card": 0.06}},
	"supernova": {"t": "blast", "r": 2, "lock": "p_legend", "n": ["超新星协议", "Supernova"], "d": ["击毁目标必定触发爆炸 · 爆炸波及伤害 ×2", "Every kill detonates, and the blast hits twice as hard"], "fx": {"burst": 1.0, "burstdmg": 1.0}},
	"singularity": {"t": "", "r": 2, "lock": "p_legend", "n": ["奇点", "Singularity"], "d": ["终极技能结束后返还 40% 充能", "Each ultimate refunds 40% of its charge"], "fx": {"ultrefund": 0.4}},
	"last_light": {"t": "", "r": 2, "lock": "p_legend", "n": ["最后的曙光", "Last Light"], "d": ["应急修复 · 防线遭受致命攻击时，立即恢复至 50% 耐久 · 每章触发 1 次", "Once per chapter, a breach is stopped and the defense recovers to 50%"], "fx": {"phoenix": 1.0}},
	"golden_age": {"t": "", "r": 2, "lock": "p_legend", "n": ["黄金时代", "Golden Age"], "d": ["战争暴利 · 资金收益 ×2，所有升级费用 +30%", "Funds earned ×2, upgrade prices +30%"], "fx": {"cash": 1.0, "cost": 0.3}},
	"lens": {"t": "cull", "r": 2, "lock": "p_legend", "n": ["引力透镜", "Gravitational Lens"], "d": ["暴击率 +20% · 暴击伤害 +100%", "Critical chance +20%, critical damage +100%"], "fx": {"crit": 0.2, "critx": 1.0}},
}

# Builds: every copy of a card counts toward its build; 3 / 6 / 9 copies change how the mechanic works.
# Cards without a build ("t": "") are general support and fit any run.
const TAG_ORDER: Array[String] = ["burn", "frost", "shock", "blast", "cull"]
const TAGS: Dictionary = {
	"burn": {"n": ["燃烧", "BURN"], "tiers": [
		{"at": 3, "d": ["火焰蔓延 · 燃烧目标被击毁时，将灼烧效果传播至附近 1 个敌人", "Burning threats spread their fire to 1 neighbour when they die"], "fx": {"spread": 1}},
		{"at": 6, "d": ["连锁燃爆 · 敌人因灼烧死亡时引发爆燃，对附近目标造成范围伤害", "Threats that burn to death explode"], "fx": {"burnblast": 1.0}},
		{"at": 9, "d": ["灼烧伤害倍率 ×2", "Burn damage ×2"], "fx": {"burnpow": 1.0}}]},
	"frost": {"n": ["冰霜", "FROST"], "tiers": [
		{"at": 3, "d": ["冻结持续时间 +0.5 秒 · 每层减速效果额外 +3%", "Freezes last 0.5 s longer, each stack slows 3% more"], "fx": {"freezetime": 0.5, "chillpow": 0.03}},
		{"at": 6, "d": ["冰裂效应 · 冻结目标被击毁时释放冰棱；巨型威胁叠满冰霜层数后触发冰裂，承受一次高额伤害", "Frozen threats burst into ice spikes; a colossal threat with full ice marks cracks for one heavy hit"], "fx": {"shatter": 1.0}},
		{"at": 9, "d": ["冰封处决 · 对冻结目标额外造成 +100% 伤害", "Damage to frozen threats another +100%"], "fx": {"vsfrozen": 1.0}}]},
	"shock": {"n": ["雷电", "SHOCK"], "tiers": [
		{"at": 3, "d": ["电弧触发概率 +10%", "Arc chance +10%"], "fx": {"zap": 0.1}},
		{"at": 6, "d": ["电弧侵蚀 · 电弧命中后使目标进入易伤状态，持续 3 秒，期间承受伤害 +20%", "Threats struck by an arc take 20% more damage for 3 s"], "fx": {"shocked": 0.2}},
		{"at": 9, "d": ["雷霆打击 · 每 1.5 秒召唤 2 道落雷。巨型威胁在场时，50% 的落雷将优先锁定该目标。", "Every 1.5 s, 2 bolts strike; with a colossal threat present, half of them hit it"], "fx": {"storm": 2}}]},
	"blast": {"n": ["爆破", "BLAST"], "tiers": [
		{"at": 3, "d": ["爆炸触发概率 +10%", "Detonation chance +10%"], "fx": {"burst": 0.1}},
		{"at": 6, "d": ["重型爆破 · 爆炸范围 +40%，爆炸伤害 +50%，并可对巨型威胁造成范围伤害", "Blast radius +40%, damage +50%, and blasts also hit colossal threats"], "fx": {"burstrad": 0.4, "burstdmg": 0.5, "burstboss": 1.0}},
		{"at": 9, "d": ["爆炸伤害额外 +100%", "Blast damage another +100%"], "fx": {"burstdmg": 1.0}}]},
	"cull": {"n": ["处决", "CULL"], "tiers": [
		{"at": 3, "d": ["处决生命值阈值 +5%", "Cull line +5%"], "fx": {"cull": 0.05}},
		{"at": 6, "d": ["暴击处决 · 暴击时处决阈值 ×2；巨型威胁生命值低于 20% 时，受到的伤害 +50%", "Critical hits double the cull line; colossal threats below 20% take 50% more"], "fx": {"critcull": 1.0, "execute": 0.5}},
		{"at": 9, "d": ["处决生命值阈值额外 +10% · 对低生命值巨型威胁的伤害额外 +100%", "Cull line another +10%; colossal threats below 20% take another 100% more"], "fx": {"cull": 0.1, "execute": 1.0}}]},
}
# Elemental reactions: a threat carrying one element that is hit by another reacts, and both are spent.
# Fire comes from Ignite, ice from Cold Front, charge from arcs. Explosions react with each of them too.
const ELEMENTS: Dictionary = {"burn": ["烈焰", "Fire"], "frost": ["冰", "Ice"], "shock": ["雷电", "Volt"]}
const REACTIONS: Dictionary = {
	"vaporize": {"pair": ["burn", "frost"], "n": ["相变反应", "PHASE SHIFT"], "d": ["冰火骤变 · 急剧温差引爆目标身上剩余的灼烧伤害，单体爆发伤害约为原来的 3 倍", "Fire + Ice: sudden heat on frozen matter, the remaining burn erupts for about triple damage"]},
	"overload": {"pair": ["burn", "shock"], "n": ["等离子爆裂", "PLASMA BURST"], "d": ["等离子爆裂 · 火焰与雷电发生反应，引发等离子爆炸，对周围敌人造成范围伤害并将其击退", "Fire + Volt: the threat ionises and bursts, hitting the area and knocking threats back"]},
	"superconduct": {"pair": ["frost", "shock"], "n": ["晶格崩解", "LATTICE BREAK"], "d": ["冰雷共振 · 电流击穿冻结晶格，使目标及周围敌人受到的伤害 +40%，持续 4 秒", "Ice + Volt: current cracks the frozen lattice; the threat and its neighbours take 40% more damage for 4 s"]},
	"flashfire": {"pair": ["blast", "burn"], "n": ["爆燃反应", "FLASHFIRE"], "d": ["燃爆 · 爆炸伤害 +50%，并对爆炸范围内的敌人施加灼烧", "Blast + Fire: the blast ignites what it hits and deals 50% more"]},
	"fracture": {"pair": ["blast", "frost"], "n": ["冰霜爆裂", "CRYO BLAST"], "d": ["霜爆 · 冻结或减速状态下的敌人受到的爆炸伤害 ×2", "Blast + Ice: chilled or frozen threats take double blast damage"]},
	"pulse": {"pair": ["blast", "shock"], "n": ["电磁脉冲", "EMP"], "d": ["电磁震爆 · 爆炸命中带电目标时，使其及周围敌人陷入 0.8 秒僵直", "Blast + Volt: charged threats and their neighbours are stunned for 0.8 s"]},
}

const RESONANCE: float = 0.015  # damage per card held
const EVOLVE_AT: int = 3  # the third copy evolves a card: it counts as four and leaves the pool
const SYNERGY_WEIGHT: float = 0.3  # each held copy of a build makes that build's cards this much likelier
const GENERAL_WEIGHT: float = 0.6  # general support cards come up less than build cards
const KEY_WEIGHT: float = 1.6  # a build you have not opened yet offers its key card more often

# Route forks before waves 3, 6 and 9: the route shapes that wave and its reward draft.
const FORK_WAVES: Array[int] = [3, 6, 9]
const ROUTES: Dictionary = {
	"elite": {"min_stage": 1, "n": ["精英狩猎", "Elite Hunt"], "w": ["本波精英单位将以集群形式进攻", "Elites swarm this wave"], "g": ["协议提纯 · 波末抽取时，普通品质协议不再出现", "Reward: a draft with no common cards"], "fx": {"elite_every": 3}, "reward": "rare"},
	"vault": {"n": ["宝库", "Vault"], "w": ["本波击毁资金收益 ×2.5", "Kills pay ×2.5 this wave"], "g": ["波末协议 · 三选一", "Reward: a protocol draft"], "fx": {"cash": 1.5}, "reward": "normal"},
	"anomaly": {"n": ["异变", "Anomaly"], "w": ["本波普通敌群生命值 +60% · 移动速度 +20%", "Threat HP +60% and speed +20% this wave"], "g": ["传奇征召 · 波末协议四选一，必定出现至少 1 张传奇协议", "Reward: four cards, one of them legendary"], "fx": {"hp": 0.6, "speed": 0.2}, "reward": "legend"},
	"twin": {"n": ["双星", "Twin Stars"], "w": ["本波普通敌群生命值 +30%", "Threat HP +30% this wave"], "g": ["双重协议 · 每波结束时，从 4 张候选协议中选择 2 张", "Reward: take two of four cards"], "fx": {"hp": 0.3}, "reward": "twin"},
	"supply": {"n": ["战地补给站", "Supply Depot"], "w": ["本波普通敌群生命值 -25%", "Threat HP -25% this wave"], "g": ["波末协议 · 三选一，额外获得 1 次刷新机会", "Reward: a draft and one extra reroll"], "fx": {"hp": -0.25}, "reward": "supply"},
}
# Random events on the other waves of a space chapter.
const EVENT_CHANCE: float = 0.35
const EVENTS: Dictionary = {
	"gold_rush": {"n": ["金色潮汐", "Gold Rush"], "d": ["本波资金收益 ×2", "Funds earned ×2 this wave"], "fx": {"cash": 1.0}},
	"meteor": {"n": ["陨星风暴", "Meteor Shower"], "d": ["本波敌方移动速度 +30% · 资金收益 +50%", "Threats move 30% faster and pay 50% more this wave"], "fx": {"speed": 0.3, "cash": 0.5}},
	"elite_raid": {"min_stage": 1, "n": ["精英突击", "Elite Raid"], "d": ["本波精英单位数量 ×2", "Twice as many elites this wave"], "fx": {"elite_every": 4}},
	"eclipse": {"n": ["日蚀", "Eclipse"], "d": ["本波暴击率 +20%", "Critical chance +20% this wave"], "fx": {"crit": 0.2}},
	"surge": {"n": ["能量激涌", "Power Surge"], "d": ["本波终极技能充能效率 ×2", "Ultimate charges twice as fast this wave"], "fx": {"ult": 1.0}},
	"swarm": {"n": ["虫潮", "Swarm"], "d": ["本波普通敌群生命值 -30% · 移动速度 +25%", "Threat HP -30% and speed +25% this wave"], "fx": {"hp": -0.3, "speed": 0.25}},
}

# Star chart: positions are in a 1600 x 900 canvas. Cost in afterglow.
const NODES: Dictionary = {
	"core": {"r": 0, "o": 0, "c": 0, "req": [], "n": ["余烬核心", "Ember Core"], "d": ["一切始于此", "Where every light begins"], "fx": {}},
	"a_glow1": {"r": 1, "o": 0, "c": 20, "req": ["core"], "n": ["余晖收集", "Afterglow Harvest"], "d": ["余晖收益 +15%", "Afterglow earned +15%"], "fx": {"afterglow": 0.15}},
	"a_glow2": {"r": 2, "o": -9, "c": 60, "req": ["a_glow1"], "n": ["恒星余晖", "Stellar Afterglow"], "d": ["余晖收益 +25%", "Afterglow earned +25%"], "fx": {"afterglow": 0.25}},
	"a_lens": {"r": 2, "o": 9, "c": 13, "req": ["a_glow1"], "n": ["余晖透镜", "Afterglow Lens"], "d": ["余晖收益 +10%", "Afterglow earned +10%"], "fx": {"afterglow": 0.1}},
	"a_dawn": {"r": 3, "o": -14, "c": 20, "req": ["a_glow2"], "n": ["晨星计划", "Morning Star"], "d": ["通关余晖 +50%", "Victory afterglow +50%"], "fx": {"winglow": 0.5}},
	"a_wreck": {"r": 3, "o": 0, "c": 20, "req": ["a_lens"], "n": ["巨星残骸", "Giant's Wreck"], "d": ["巨型威胁余晖奖励 +25%", "Colossal threats pay 25% more afterglow"], "fx": {"bossglow": 0.25}},
	"a_dust": {"r": 3, "o": 14, "c": 20, "req": ["a_lens"], "n": ["星尘", "Stardust"], "d": ["余晖收益 +10%", "Afterglow earned +10%"], "fx": {"afterglow": 0.1}},
	"a_echo": {"r": 4, "o": -9, "c": 30, "req": ["a_dawn"], "n": ["末日余响", "Doom Echo"], "d": ["末日馈赠 · 每提升 1 级末日难度，余晖收益额外增加 5%", "Each doom level pays 5% more afterglow"], "fx": {"doomglow": 0.05}},
	"a_wreck2": {"r": 4, "o": 9, "c": 30, "req": ["a_dust"], "n": ["巨星残骸 II", "Giant's Wreck II"], "d": ["巨型威胁余晖收益额外 +25%", "Colossal threats pay another 25% more afterglow"], "fx": {"bossglow": 0.25}},
	"a_echo2": {"r": 5, "o": -14, "c": 44, "req": ["a_echo"], "n": ["末日余响 II", "Doom Echo II"], "d": ["末日馈赠 II · 每提升 1 级末日难度，余晖收益再增加 5%", "Each doom level pays another 5% more afterglow"], "fx": {"doomglow": 0.05}},
	"a_dawn2": {"r": 5, "o": 0, "c": 44, "req": ["a_echo"], "n": ["晨星计划 II", "Morning Star II"], "d": ["通关余晖再 +50%", "Victory afterglow another +50%"], "fx": {"winglow": 0.5}},
	"a_glow3": {"r": 5, "o": 14, "c": 44, "req": ["a_wreck2"], "n": ["余晖收集 II", "Afterglow Harvest II"], "d": ["余晖收益 +15%", "Afterglow earned +15%"], "fx": {"afterglow": 0.15}},
	"a_echo3": {"r": 6, "o": -7, "c": 62, "req": ["a_echo2"], "n": ["末日余响 III", "Doom Echo III"], "d": ["末日馈赠 II · 每提升 1 级末日难度，余晖收益再增加 5%", "Each doom level pays another 5% more afterglow"], "fx": {"doomglow": 0.05}},
	"a_glow4": {"r": 6, "o": 7, "c": 62, "req": ["a_glow3"], "n": ["恒星余晖 II", "Stellar Afterglow II"], "d": ["余晖收益 +20%", "Afterglow earned +20%"], "fx": {"afterglow": 0.2}},
	"a_key": {"r": 7, "o": 0, "c": 120, "req": ["a_echo3", "a_glow4"], "n": ["余晖潮汐", "Afterglow Tide"], "d": ["主星 · 巨型威胁掉落的余晖 ×2", "Keystone: colossal threats pay double afterglow"], "fx": {"bossglow": 1.0}, "key": true},
	"a_nova": {"r": 8, "o": 0, "c": 80, "req": ["a_key"], "n": ["超新星 · 余晖增幅", "Supernova · Afterglow"], "d": ["每层余晖收益 +3% · 可无限叠加", "+3% afterglow per level, no limit"], "fx": {"afterglow": 0.03}, "nova": true},
	"e_cash": {"r": 1, "o": 0, "c": 6, "req": ["core"], "n": ["启动资金", "Seed Funds"], "d": ["初始资金 +$120", "Start each campaign with $120"], "fx": {"start_cash": 120}},
	"e_auto": {"r": 2, "o": -9, "c": 20, "req": ["e_cash"], "n": ["自动化先驱", "Early Automation"], "d": ["自动防御系统 · 第 3 波起开放购买", "Auto defense opens from wave 3"], "fx": {"early_auto": 1}},
	"e_eco": {"r": 2, "o": 9, "c": 16, "req": ["e_cash"], "n": ["战时经济", "War Economy"], "d": ["资金获取效率 +10%", "Funds earned +10%"], "fx": {"cash": 0.1}},
	"e_bonds": {"r": 3, "o": -14, "c": 20, "req": ["e_auto"], "n": ["战时债券", "War Bonds"], "d": ["初始资金额外 +$400", "Start each campaign with $400 more"], "fx": {"start_cash": 400}},
	"e_turret": {"r": 3, "o": 0, "c": 30, "req": ["e_eco"], "n": ["遗留炮塔", "Legacy Turrets"], "d": ["开局额外部署 4 座炮台", "Start with 4 turrets"], "fx": {"start_turrets": 4}},
	"e_cost": {"r": 3, "o": 14, "c": 40, "req": ["e_eco"], "n": ["采购网络", "Supply Network"], "d": ["升级价格 -8%", "Upgrade prices -8%"], "fx": {"cost": -0.08}},
	"e_lean": {"r": 4, "o": -9, "c": 30, "req": ["e_bonds"], "n": ["优化采购", "Lean Procurement"], "d": ["升级价格 -5%", "Upgrade prices -5%"], "fx": {"cost": -0.05}},
	"e_mil": {"r": 4, "o": 9, "c": 30, "req": ["e_cost"], "n": ["军工复合体", "Military Industry"], "d": ["资金获取效率 +12%", "Funds earned +12%"], "fx": {"cash": 0.12}},
	"e_reserve": {"r": 5, "o": -14, "c": 44, "req": ["e_lean"], "n": ["战略储备", "Strategic Reserve"], "d": ["初始资金额外 +$900", "Start each campaign with $900 more"], "fx": {"start_cash": 900}},
	"e_bulk": {"r": 5, "o": 0, "c": 44, "req": ["e_lean"], "n": ["批量议价", "Bulk Bargaining"], "d": ["升级价格 -5%", "Upgrade prices -5%"], "fx": {"cost": -0.05}},
	"e_spoils": {"r": 5, "o": 14, "c": 44, "req": ["e_mil"], "n": ["战争红利", "Spoils of War"], "d": ["资金获取效率 +15%", "Funds earned +15%"], "fx": {"cash": 0.15}},
	"e_budget": {"r": 6, "o": -7, "c": 62, "req": ["e_reserve"], "n": ["国防预算", "Defense Budget"], "d": ["资金收益 +10% · 升级费用 -3%", "Funds +10%, upgrade prices -3%"], "fx": {"cash": 0.1, "cost": -0.03}},
	"e_chain": {"r": 6, "o": 7, "c": 62, "req": ["e_spoils"], "n": ["供应链", "Supply Chain"], "d": ["升级价格 -7%", "Upgrade prices -7%"], "fx": {"cost": -0.07}},
	"e_key": {"r": 7, "o": 0, "c": 120, "req": ["e_budget", "e_chain"], "n": ["复利引擎", "Compound Engine"], "d": ["主星 · 每波开始时获得当前资金 3% 的利息，最高不超过本波收益的 200%", "Keystone: each wave pays 3% interest on your funds (at most twice the wave's income)"], "fx": {"interest": 0.03}, "key": true},
	"e_nova": {"r": 8, "o": 0, "c": 80, "req": ["e_key"], "n": ["超新星 · 经济增益", "Supernova · Economy"], "d": ["资金收益每级 +3% · 可无限升级", "+3% funds per level, no limit"], "fx": {"cash": 0.03}, "nova": true},
	"t_cal1": {"r": 1, "o": 0, "c": 7, "req": ["core"], "n": ["精密校准", "Turret Calibration"], "d": ["单座炮台伤害 +20%", "Each turret deals 20% more damage"], "fx": {"turret": 0.01}},
	"t_post": {"r": 2, "o": -9, "c": 13, "req": ["t_cal1"], "n": ["前哨阵地", "Outpost"], "d": ["开局额外部署 2 座炮台", "Start with 2 turrets"], "fx": {"start_turrets": 2}},
	"t_cal2": {"r": 2, "o": 9, "c": 13, "req": ["t_cal1"], "n": ["精密校准 II", "Turret Calibration II"], "d": ["单座炮台伤害额外 +20%", "Each turret deals another 20% more damage"], "fx": {"turret": 0.01}},
	"t_supply": {"r": 3, "o": -14, "c": 20, "req": ["t_post"], "n": ["战场补给网络", "Supply Line"], "d": ["初始炮台数量 +3", "Start with 3 more turrets"], "fx": {"start_turrets": 3}},
	"t_link": {"r": 3, "o": 0, "c": 20, "req": ["t_cal2"], "n": ["协同齐射", "Linked Fire"], "d": ["单座炮台伤害额外 +20%", "Each turret deals another 20% more damage"], "fx": {"turret": 0.01}},
	"t_heavy": {"r": 3, "o": 14, "c": 20, "req": ["t_cal2"], "n": ["重型炮管", "Heavy Barrels"], "d": ["单座炮台伤害额外 +30%", "Each turret deals another 30% more damage"], "fx": {"turret": 0.015}},
	"t_base": {"r": 4, "o": -9, "c": 30, "req": ["t_supply"], "n": ["前沿基地", "Forward Base"], "d": ["初始炮台数量 +4", "Start with 4 more turrets"], "fx": {"start_turrets": 4}},
	"t_cal3": {"r": 4, "o": 9, "c": 30, "req": ["t_heavy"], "n": ["精密校准 III", "Turret Calibration III"], "d": ["单座炮台伤害额外 +30%", "Each turret deals another 30% more damage"], "fx": {"turret": 0.015}},
	"t_armor": {"r": 5, "o": -14, "c": 44, "req": ["t_base"], "n": ["强化炮位", "Hardened Emplacements"], "d": ["防线承伤 -5%", "Defense takes 5% less damage"], "fx": {"breach": -0.05}},
	"t_net": {"r": 5, "o": 0, "c": 44, "req": ["t_base"], "n": ["交叉火网", "Fire Net"], "d": ["单座炮台伤害额外 +40%", "Each turret deals another 40% more damage"], "fx": {"turret": 0.02}},
	"t_works": {"r": 5, "o": 14, "c": 44, "req": ["t_cal3"], "n": ["炮台工业化", "Turret Works"], "d": ["初始炮台数量 +4", "Start with 4 more turrets"], "fx": {"start_turrets": 4}},
	"t_cross": {"r": 6, "o": -7, "c": 62, "req": ["t_armor"], "n": ["交错火网", "Crossfire"], "d": ["单座炮台伤害额外 +40%", "Each turret deals another 40% more damage"], "fx": {"turret": 0.02}},
	"t_wall": {"r": 6, "o": 7, "c": 62, "req": ["t_works"], "n": ["钢铁防线", "Steel Line"], "d": ["初始炮台数量 +6", "Start with 6 more turrets"], "fx": {"start_turrets": 6}},
	"t_key": {"r": 7, "o": 0, "c": 120, "req": ["t_cross", "t_wall"], "n": ["钢铁之环", "Ring of Steel"], "d": ["主星 · 初始炮台数量 +8 · 单座炮台伤害 +60%", "Keystone: start with 8 more turrets, each dealing 60% more damage"], "fx": {"start_turrets": 8, "turret": 0.03}, "key": true},
	"t_nova": {"r": 8, "o": 0, "c": 80, "req": ["t_key"], "n": ["超新星 · 炮台强化", "Supernova · Turrets"], "d": ["单座炮台伤害每级 +8% · 可无限升级", "+8% turret damage per level, no limit"], "fx": {"turret": 0.004}, "nova": true},
	"u_charge": {"r": 1, "o": 0, "c": 8, "req": ["core"], "n": ["充能 I", "Charge I"], "d": ["终极技能充能速度 +15%", "Ultimate charges 15% faster"], "fx": {"ult": 0.15}},
	"u_warm": {"r": 2, "o": -9, "c": 20, "req": ["u_charge"], "n": ["余温", "Afterheat"], "d": ["预充能 · 每章开始时，终极技能拥有 30% 初始能量", "Each chapter starts with 30% ultimate charge"], "fx": {"warm_ult": 0.3}},
	"u_time": {"r": 2, "o": 9, "c": 24, "req": ["u_charge"], "n": ["拦截窗口", "Interception Window"], "d": ["巨型威胁撞击倒计时延长 10%", "Colossal threats take 10% longer to impact"], "fx": {"bosstime": 0.1}},
	"u_warm2": {"r": 3, "o": -14, "c": 20, "req": ["u_warm"], "n": ["余温 II", "Afterheat II"], "d": ["预充能强化 · 每章开始时，终极技能额外获得 20% 充能", "Each chapter starts with 20% more ultimate charge"], "fx": {"warm_ult": 0.2}},
	"u_first": {"r": 3, "o": 0, "c": 20, "req": ["u_time"], "n": ["先发制人", "First Strike"], "d": ["巨型威胁登场时，终极技能充能 +20%", "When a colossal threat appears, the ultimate gains 20% charge"], "fx": {"ultboss": 0.2}},
	"u_charge2": {"r": 3, "o": 14, "c": 36, "req": ["u_time"], "n": ["充能 II", "Charge II"], "d": ["终极技能充能速度 +25%", "Ultimate charges 25% faster"], "fx": {"ult": 0.25}},
	"u_refund": {"r": 4, "o": -9, "c": 30, "req": ["u_warm2"], "n": ["奇点回流", "Singular Return"], "d": ["终极技能结束后返还 20% 充能", "Each ultimate refunds 20% of its charge"], "fx": {"ultrefund": 0.2}},
	"u_time2": {"r": 4, "o": 9, "c": 30, "req": ["u_charge2"], "n": ["拦截窗口 II", "Interception Window II"], "d": ["巨型威胁撞击倒计时延长 8%", "Colossal threats take 8% longer to impact"], "fx": {"bosstime": 0.08}},
	"u_charge3": {"r": 5, "o": -14, "c": 44, "req": ["u_refund"], "n": ["充能 III", "Charge III"], "d": ["终极技能充能速度 +15%", "Ultimate charges 15% faster"], "fx": {"ult": 0.15}},
	"u_refund2": {"r": 5, "o": 0, "c": 44, "req": ["u_refund"], "n": ["奇点回流 II", "Singular Return II"], "d": ["终极技能结束后再返还 15% 充能", "Each ultimate refunds 15% more charge"], "fx": {"ultrefund": 0.15}},
	"u_reactor": {"r": 5, "o": 14, "c": 44, "req": ["u_time2"], "n": ["反应堆", "Reactor"], "d": ["终极技能充能速度 +10%，巨型威胁出现时充能 15%", "Ultimate charges 10% faster and gains 15% when a colossal threat appears"], "fx": {"ult": 0.1, "ultboss": 0.15}},
	"u_time3": {"r": 6, "o": -7, "c": 62, "req": ["u_charge3"], "n": ["拦截窗口 III", "Interception Window III"], "d": ["巨型威胁撞击倒计时延长 10%", "Colossal threats take 10% longer to impact"], "fx": {"bosstime": 0.1}},
	"u_charge4": {"r": 6, "o": 7, "c": 62, "req": ["u_reactor"], "n": ["充能 IV", "Charge IV"], "d": ["终极技能充能速度 +20%", "Ultimate charges 20% faster"], "fx": {"ult": 0.2}},
	"u_key": {"r": 7, "o": 0, "c": 120, "req": ["u_time3", "u_charge4"], "n": ["满弦蓄势", "Full Draw"], "d": ["主星 · 进入新章节时，终极技能直接就绪，无需充能", "Keystone: every chapter starts with the ultimate fully charged"], "fx": {"warm_ult": 1.0}, "key": true},
	"u_nova": {"r": 8, "o": 0, "c": 80, "req": ["u_key"], "n": ["超新星 · 终极充能", "Supernova · Ultimate"], "d": ["终极技能充能效率每级 +3% · 可无限升级", "+3% ultimate charge rate per level, no limit"], "fx": {"ult": 0.03}, "nova": true},
	"d_armor1": {"r": 1, "o": 0, "c": 7, "req": ["core"], "n": ["装甲强化 I", "Armor I"], "d": ["防线承伤 -5%", "Defense takes 5% less damage"], "fx": {"breach": -0.05}},
	"d_radar": {"r": 2, "o": -9, "c": 13, "req": ["d_armor1"], "n": ["预警雷达", "Early Warning"], "d": ["巨型威胁撞击倒计时延长 5%", "Colossal threats take 5% longer to impact"], "fx": {"bosstime": 0.05}},
	"d_weaken1": {"r": 2, "o": 9, "c": 13, "req": ["d_armor1"], "n": ["干扰力场", "Jamming Field"], "d": ["敌群最大生命值 -3%", "Threats have 3% less HP"], "fx": {"hp": -0.03}},
	"d_radar2": {"r": 3, "o": -14, "c": 20, "req": ["d_radar"], "n": ["深空预警雷达", "Deep Radar"], "d": ["巨型威胁撞击倒计时延长 5%", "Colossal threats take 5% longer to impact"], "fx": {"bosstime": 0.05}},
	"d_armor2": {"r": 3, "o": 0, "c": 20, "req": ["d_weaken1"], "n": ["装甲强化 II", "Armor II"], "d": ["防线承伤 -7%", "Defense takes 7% less damage"], "fx": {"breach": -0.07}},
	"d_slow1": {"r": 3, "o": 14, "c": 20, "req": ["d_weaken1"], "n": ["引力牵引", "Gravity Drag"], "d": ["敌方单位移动速度 -3%", "Threats move 3% slower"], "fx": {"speed": -0.03}},
	"d_giant1": {"r": 4, "o": -9, "c": 30, "req": ["d_radar2"], "n": ["巨兽猎手", "Giantbane"], "d": ["巨型威胁最大生命值 -5%", "Colossal threats have 5% less HP"], "fx": {"bosshp": -0.05}},
	"d_weaken2": {"r": 4, "o": 9, "c": 30, "req": ["d_slow1"], "n": ["干扰力场 II", "Jamming Field II"], "d": ["敌群最大生命值 -4%", "Threats have 4% less HP"], "fx": {"hp": -0.04}},
	"d_armor3": {"r": 5, "o": -14, "c": 44, "req": ["d_giant1"], "n": ["装甲强化 III", "Armor III"], "d": ["防线承伤 -8%", "Defense takes 8% less damage"], "fx": {"breach": -0.08}},
	"d_radar3": {"r": 5, "o": 0, "c": 44, "req": ["d_giant1"], "n": ["预警网", "Warning Net"], "d": ["巨型威胁撞击倒计时延长 6%", "Colossal threats take 6% longer to impact"], "fx": {"bosstime": 0.06}},
	"d_slow2": {"r": 5, "o": 14, "c": 44, "req": ["d_weaken2"], "n": ["引力牵引 II", "Gravity Drag II"], "d": ["敌方单位移动速度 -3%", "Threats move 3% slower"], "fx": {"speed": -0.03}},
	"d_giant2": {"r": 6, "o": -7, "c": 62, "req": ["d_armor3"], "n": ["巨兽猎手 II", "Giantbane II"], "d": ["巨型威胁最大生命值 -6%", "Colossal threats have 6% less HP"], "fx": {"bosshp": -0.06}},
	"d_weaken3": {"r": 6, "o": 7, "c": 62, "req": ["d_slow2"], "n": ["干扰力场 III", "Jamming Field III"], "d": ["敌群最大生命值 -5%", "Threats have 5% less HP"], "fx": {"hp": -0.05}},
	"d_key": {"r": 7, "o": 0, "c": 120, "req": ["d_giant2", "d_weaken3"], "n": ["最后的曙光", "Last Light"], "d": ["主星 · 防线濒临失守时启动紧急修复，耐久恢复至 50% · 每章限触发一次", "Keystone: once per chapter, a breach is stopped and the defense recovers to 50%"], "fx": {"phoenix": 1}, "key": true},
	"d_nova": {"r": 8, "o": 0, "c": 80, "req": ["d_key"], "n": ["超新星 · 防线守护", "Supernova · Bulwark"], "d": ["防线承受伤害每级 -2% · 可无限升级", "-2% damage taken per level, no limit"], "fx": {"breach": -0.02}, "nova": true},
	"b_grav1": {"r": 1, "o": 0, "c": 7, "req": ["core"], "n": ["引力科技", "Gravitation"], "d": ["天体武器伤害 +10%", "Celestial weapons deal 10% more damage"], "fx": {"body": 0.1}},
	"b_lease": {"r": 2, "o": -9, "c": 13, "req": ["b_grav1"], "n": ["轨道租约", "Orbital Lease"], "d": ["天体改装价格 -10%", "Converting celestial bodies costs 10% less"], "fx": {"bodycost": -0.1}},
	"b_grav2": {"r": 2, "o": 9, "c": 13, "req": ["b_grav1"], "n": ["轨道演算", "Orbital Mechanics"], "d": ["天体武器伤害 +10%", "Celestial weapons deal 10% more damage"], "fx": {"body": 0.1}},
	"b_lease2": {"r": 3, "o": -14, "c": 20, "req": ["b_lease"], "n": ["轨道租约 II", "Orbital Lease II"], "d": ["天体改装价格再 -10%", "Converting celestial bodies costs another 10% less"], "fx": {"bodycost": -0.1}},
	"b_tide": {"r": 3, "o": 0, "c": 20, "req": ["b_grav2"], "n": ["潮汐锁定", "Tidal Lock"], "d": ["天体武器伤害 +12%", "Celestial weapons deal 12% more damage"], "fx": {"body": 0.12}},
	"b_grav3": {"r": 3, "o": 14, "c": 20, "req": ["b_grav2"], "n": ["引力弹射", "Gravity Sling"], "d": ["天体武器伤害 +12%", "Celestial weapons deal 12% more damage"], "fx": {"body": 0.12}},
	"b_lease3": {"r": 4, "o": -9, "c": 30, "req": ["b_lease2"], "n": ["星系测绘", "System Survey"], "d": ["天体改装价格再 -10%", "Converting celestial bodies costs another 10% less"], "fx": {"bodycost": -0.1}},
	"b_roche": {"r": 4, "o": 9, "c": 30, "req": ["b_grav3"], "n": ["洛希极限", "Roche Limit"], "d": ["天体武器伤害 +15%", "Celestial weapons deal 15% more damage"], "fx": {"body": 0.15}},
	"b_halo": {"r": 5, "o": -14, "c": 44, "req": ["b_lease3"], "n": ["光环", "Halo"], "d": ["天体武器伤害 +15%", "Celestial weapons deal 15% more damage"], "fx": {"body": 0.15}},
	"b_lease4": {"r": 5, "o": 0, "c": 44, "req": ["b_lease3"], "n": ["星系测绘 II", "System Survey II"], "d": ["天体改装价格再 -10%", "Converting celestial bodies costs another 10% less"], "fx": {"bodycost": -0.1}},
	"b_lagrange": {"r": 5, "o": 14, "c": 44, "req": ["b_roche"], "n": ["拉格朗日点", "Lagrange Point"], "d": ["天体武器伤害 +18%", "Celestial weapons deal 18% more damage"], "fx": {"body": 0.18}},
	"b_resonance": {"r": 6, "o": -7, "c": 62, "req": ["b_halo"], "n": ["轨道共振", "Orbital Resonance"], "d": ["天体武器伤害 +20%", "Celestial weapons deal 20% more damage"], "fx": {"body": 0.2}},
	"b_well": {"r": 6, "o": 7, "c": 62, "req": ["b_lagrange"], "n": ["引力深井", "Deep Well"], "d": ["天体武器伤害 +20%", "Celestial weapons deal 20% more damage"], "fx": {"body": 0.2}},
	"b_key": {"r": 7, "o": 0, "c": 120, "req": ["b_resonance", "b_well"], "n": ["天穹投送", "Sky Drop"], "d": ["主星 · 每章首颗天体自动完成改装，无需额外操作", "Keystone: each chapter begins with its first celestial body already converted"], "fx": {"free_body": 1}, "key": true},
	"b_nova": {"r": 8, "o": 0, "c": 80, "req": ["b_key"], "n": ["超新星 · 天体武装", "Supernova · Celestial"], "d": ["天体武器伤害每级 +3% · 可无限升级", "+3% celestial damage per level, no limit"], "fx": {"body": 0.03}, "nova": true},
	"c_print1": {"r": 1, "o": 0, "c": 7, "req": ["core"], "n": ["电路拓展蓝图", "Circuit Blueprint"], "d": ["防线电路 · 芯片购买费用 -5%", "Defense Circuit chips cost 5% less"], "fx": {"chipcost": -0.05}},
	"c_reload": {"r": 2, "o": -9, "c": 13, "req": ["c_print1"], "n": ["预装供弹", "Primed Feed"], "d": ["初始装填效率提升至 Lv.5", "Start with Reload Lv.5"], "fx": {"start_reload": 5}},
	"c_print2": {"r": 2, "o": 9, "c": 13, "req": ["c_print1"], "n": ["电路拓展蓝图 II", "Circuit Blueprint II"], "d": ["防线电路 · 芯片购买费用额外 -5%", "Defense Circuit chips cost another 5% less"], "fx": {"chipcost": -0.05}},
	"c_crit": {"r": 3, "o": -14, "c": 20, "req": ["c_reload"], "n": ["预装瞄具", "Primed Sights"], "d": ["解锁「能量暴击」时，初始等级提升至 Lv.4", "Critical starts at Lv.4 once it opens"], "fx": {"start_crit": 4}},
	"c_etch": {"r": 3, "o": 0, "c": 20, "req": ["c_print2"], "n": ["高精度蚀刻", "Etching"], "d": ["防线电路 · 芯片购买费用额外 -6%", "Defense Circuit chips cost another 6% less"], "fx": {"chipcost": -0.06}},
	"c_area": {"r": 3, "o": 14, "c": 20, "req": ["c_print2"], "n": ["预装引信", "Primed Fuses"], "d": ["火力覆盖解锁时，直接提升至 Lv.4", "Area starts at Lv.4 once it opens"], "fx": {"start_area": 4}},
	"c_reload2": {"r": 4, "o": -9, "c": 30, "req": ["c_crit"], "n": ["预装供弹 II", "Primed Feed II"], "d": ["初始装填效率等级额外 +5", "Start with 5 more levels of Reload"], "fx": {"start_reload": 5}},
	"c_pierce": {"r": 4, "o": 9, "c": 30, "req": ["c_area"], "n": ["预装穿甲", "Primed Penetrators"], "d": ["弹头贯穿解锁后，初始等级直接提升至 Lv.4", "Pierce starts at Lv.4 once it opens"], "fx": {"start_pierce": 4}},
	"c_targets": {"r": 5, "o": -14, "c": 44, "req": ["c_reload2"], "n": ["预装锁定", "Primed Lock-on"], "d": ["多重锁定开放时直接 Lv.4", "Targets starts at Lv.4 once it opens"], "fx": {"start_targets": 4}},
	"c_etch2": {"r": 5, "o": 0, "c": 44, "req": ["c_reload2"], "n": ["高精度蚀刻 II", "Etching II"], "d": ["防线电路 · 芯片购买费用额外 -6%", "Defense Circuit chips cost another 6% less"], "fx": {"chipcost": -0.06}},
	"c_crit2": {"r": 5, "o": 14, "c": 44, "req": ["c_pierce"], "n": ["预装瞄具 II", "Primed Sights II"], "d": ["解锁「能量暴击」时，初始等级额外 +4", "Critical starts 4 levels higher once it opens"], "fx": {"start_crit": 4}},
	"c_print3": {"r": 6, "o": -7, "c": 62, "req": ["c_targets"], "n": ["量子蓝图", "Quantum Blueprint"], "d": ["防线电路 · 芯片购买费用额外 -8%", "Defense Circuit chips cost another 8% less"], "fx": {"chipcost": -0.08}},
	"c_area2": {"r": 6, "o": 7, "c": 62, "req": ["c_crit2"], "n": ["预装引信 II", "Primed Fuses II"], "d": ["火力覆盖解锁时，初始等级额外 +4", "Area starts 4 levels higher once it opens"], "fx": {"start_area": 4}},
	"c_key": {"r": 7, "o": 0, "c": 120, "req": ["c_print3", "c_area2"], "n": ["预装电路", "Prewired"], "d": ["主星 · 开局自动装备「引燃」「寒流」「导电」芯片", "Keystone: every campaign starts with Ignite, Chill Wave and Conductor powered"], "fx": {"chip_ignite": 1, "chip_chill_wave": 1, "chip_conductor": 1}, "key": true},
	"c_nova": {"r": 8, "o": 0, "c": 80, "req": ["c_key"], "n": ["超新星 · 电路优化", "Supernova · Circuit"], "d": ["升级费用每级 -1% · 可无限升级", "-1% upgrade prices per level, no limit"], "fx": {"cost": -0.01}, "nova": true},
	"f_dmg1": {"r": 1, "o": 0, "c": 6, "req": ["core"], "n": ["火力强化 I", "Firepower I"], "d": ["伤害 +10%", "Damage +10%"], "fx": {"dmg": 0.1}},
	"f_crit": {"r": 2, "o": -9, "c": 12, "req": ["f_dmg1"], "n": ["精确瞄准", "Ballistics"], "d": ["暴击率 +5%", "Critical chance +5%"], "fx": {"crit": 0.05}},
	"f_dmg2": {"r": 2, "o": 9, "c": 16, "req": ["f_dmg1"], "n": ["火力强化 II", "Firepower II"], "d": ["伤害 +15%", "Damage +15%"], "fx": {"dmg": 0.15}},
	"f_siege1": {"r": 3, "o": -14, "c": 20, "req": ["f_crit"], "n": ["装甲穿透技术", "Penetration"], "d": ["巨型威胁伤害 +15%", "Damage to colossal threats +15%"], "fx": {"bossdmg": 0.15}},
	"f_start": {"r": 3, "o": 0, "c": 30, "req": ["f_dmg2"], "n": ["预装弹头", "Primed Warheads"], "d": ["初始弹头基础伤害提升至 Lv.5", "Start with Warhead Damage Lv.5"], "fx": {"start_damage": 5}},
	"f_dmg3": {"r": 3, "o": 14, "c": 40, "req": ["f_dmg2"], "n": ["火力强化 III", "Firepower III"], "d": ["伤害 +25%", "Damage +25%"], "fx": {"dmg": 0.25}},
	"f_rate1": {"r": 4, "o": -9, "c": 30, "req": ["f_siege1"], "n": ["速射 I", "Rapid Fire I"], "d": ["射速 +8%", "Fire rate +8%"], "fx": {"rate": 0.08}},
	"f_critx1": {"r": 4, "o": 9, "c": 30, "req": ["f_dmg3"], "n": ["终结一击", "Deadly Strike"], "d": ["暴击伤害 +30%", "Critical damage +30%"], "fx": {"critx": 0.3}},
	"f_rate2": {"r": 5, "o": -14, "c": 44, "req": ["f_rate1"], "n": ["速射 II", "Rapid Fire II"], "d": ["射速 +12%", "Fire rate +12%"], "fx": {"rate": 0.12}},
	"f_start2": {"r": 5, "o": 0, "c": 44, "req": ["f_rate1"], "n": ["预装弹头 II", "Primed Warheads II"], "d": ["初始弹头基础伤害等级额外 +5", "Start with 5 more levels of Warhead Damage"], "fx": {"start_damage": 5}},
	"f_dmg4": {"r": 5, "o": 14, "c": 44, "req": ["f_critx1"], "n": ["火力强化 IV", "Firepower IV"], "d": ["伤害 +30%", "Damage +30%"], "fx": {"dmg": 0.3}},
	"f_siege2": {"r": 6, "o": -7, "c": 62, "req": ["f_rate2"], "n": ["攻城战术", "Siegecraft"], "d": ["巨型威胁伤害 +25%", "Damage to colossal threats +25%"], "fx": {"bossdmg": 0.25}},
	"f_crit2": {"r": 6, "o": 7, "c": 62, "req": ["f_dmg4"], "n": ["致命瞄准", "Lethal Precision"], "d": ["暴击率 +5% · 暴击伤害 +30%", "Critical chance +5%, critical damage +30%"], "fx": {"crit": 0.05, "critx": 0.3}},
	"f_key": {"r": 7, "o": 0, "c": 120, "req": ["f_siege2", "f_crit2"], "n": ["星核弹头", "Starcore Warheads"], "d": ["主星 · 暴击伤害 +100% · 暴击率 +5%", "Keystone: critical damage +100%, critical chance +5%"], "fx": {"critx": 1.0, "crit": 0.05}, "key": true},
	"f_nova": {"r": 8, "o": 0, "c": 80, "req": ["f_key"], "n": ["超新星 · 火力增幅", "Supernova · Firepower"], "d": ["每层伤害 +3% · 可无限叠加", "+3% damage per level, no limit"], "fx": {"dmg": 0.03}, "nova": true},
	# The protocol branch only shows with the roguelite layer.
	"p_reroll": {"r": 1, "o": 0, "c": 10, "req": ["core"], "n": ["重新抽取", "Reroll"], "d": ["协议刷新 · 每章可重新抽取 1 次协议选项", "One protocol reroll per chapter"], "fx": {"rerolls": 1}},
	"p_rare": {"r": 2, "o": -9, "c": 20, "req": ["p_reroll"], "n": ["高阶信号", "Rare Signal"], "d": ["稀有及传奇协议的出现概率提升", "Rare and legendary protocols appear more often"], "fx": {"rare": 1.0}},
	"p_legend": {"r": 2, "o": 9, "c": 30, "req": ["p_reroll"], "n": ["传说级协议", "Legendary Protocols"], "d": ["解锁 6 张传奇级协议", "Unlock the six legendary protocols"], "fx": {}},
	"p_open": {"r": 3, "o": 0, "c": 24, "req": ["p_legend"], "n": ["初始战备协议", "Opening Protocol"], "d": ["战役开局立即获得 1 次协议抽取机会", "Draft a protocol as the campaign begins"], "fx": {"open_draft": 1}},
	"p_four": {"r": 3, "o": 14, "c": 50, "req": ["p_legend"], "n": ["额外协议选项", "Fourth Option"], "d": ["扩充选项 · 每次抽取协议时，额外出现 1 张候选卡", "Every draft offers one more card"], "fx": {"choices": 1}},
}
# Lighting every star of a constellation (keystone included, supernova aside) adds this.
const BRANCH_BONUS: Dictionary = {
	"f": {"n": ["火力精通 · 全局伤害 +20%", "Firepower complete: damage +20%"], "fx": {"dmg": 0.2}},
	"e": {"n": ["经济精通 · 全局资金收益 +20%", "Economy complete: funds +20%"], "fx": {"cash": 0.2}},
	"u": {"n": ["终极技能圆满：终极技能充能速度 +20%", "Ultimate complete: ultimate charges 20% faster"], "fx": {"ult": 0.2}},
	"a": {"n": ["余晖圆满：余晖收益 +20%", "Afterglow complete: afterglow +20%"], "fx": {"afterglow": 0.2}},
	"t": {"n": ["炮台精通 · 每座炮台造成的伤害 +100%", "Turrets complete: each turret deals 100% more damage"], "fx": {"turret": 0.05}},
	"b": {"n": ["天体圆满：天体武器伤害 +25%", "Celestial complete: celestial weapons deal 25% more damage"], "fx": {"body": 0.25}},
	"c": {"n": ["电路精通 · 全局升级费用 -5%，芯片购买费用 -10%", "Circuit complete: upgrades 5% cheaper, chips 10% cheaper"], "fx": {"cost": -0.05, "chipcost": -0.1}},
	"d": {"n": ["守御圆满：防线所受伤害 -15%", "Bulwark complete: defense takes 15% less damage"], "fx": {"breach": -0.15}},
}
const NOVA_GROWTH: float = 1.3  # each supernova level costs this much more than the last

const DOOM: Array = [
	{"n": ["敌群最大生命值 +30%", "Threat HP +30%"], "fx": {"hp": 0.3}},
	{"n": ["巨型威胁撞击倒计时缩短 15%", "Colossal threats impact 15% sooner"], "fx": {"bosstime": -0.15}},
	{"n": ["资金收益 -15%", "Funds earned -15%"], "fx": {"cash": -0.15}},
	{"n": ["防线承受伤害 +40%", "Defense takes 40% more damage"], "fx": {"breach": 0.4}},
	{"n": ["巨型威胁最大生命值 +50%", "Colossal threat HP +50%"], "fx": {"bosshp": 0.5}},
	{"n": ["敌方单位移动速度 +15%", "Threats move 15% faster"], "fx": {"speed": 0.15}},
	{"n": ["敌群最大生命值额外 +40%", "Threat HP another +40%"], "fx": {"hp": 0.4}},
	{"n": ["升级价格 +20%", "Upgrade prices +20%"], "fx": {"cost": 0.2}},
	{"n": ["巨型威胁技能释放频率提高", "Colossal threats use skills more often"], "fx": {"skillcd": -0.3}},
	{"n": ["敌群与巨型威胁最大生命值额外 +60%", "Threat and colossal threat HP another +60%"], "fx": {"hp": 0.6, "bosshp": 0.6}},
]
const MAX_DOOM: int = 10
const AFTERGLOW_PER_DOOM: float = 0.35
const VICTORY_AFTERGLOW: int = 20
const SIEGE_AFTERGLOW: int = 6  # Core Siege: each enemy core down, and the clear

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
var extra_fx: Array = []  # TODO 399: the main protocol specialisations (civ.gd), folded in like cards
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
	for e in extra_fx:
		add(e)
	for id in nodes:
		if NODES.has(id):
			add(NODES[id].fx)
	for branch in BRANCH_BONUS:
		if branch_complete(nodes, branch):
			add(BRANCH_BONUS[branch].fx)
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

func table() -> Dictionary:
	# The effect totals themselves, for hot paths that read many keys per hit (read-only).
	if cache.is_empty():
		rebuild()
	return cache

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

static func branch_of(id: String) -> String:
	return "" if id == "core" else id.substr(0, 1)

static func branch_ids(branch: String) -> Array[String]:
	# Every star of a constellation that counts toward completing it (not its supernova).
	var out: Array[String] = []
	for id in NODES:
		if branch_of(id) == branch and not bool(NODES[id].get("nova", false)):
			out.append(id)
	return out

static func branch_complete(owned: Array, branch: String) -> bool:
	var ids: Array[String] = branch_ids(branch)
	if ids.is_empty():
		return false
	for id in ids:
		if not id in owned:
			return false
	return true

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
	return int(round(2.0 * (stage + 1) * (1.0 + (AFTERGLOW_PER_DOOM + fx("doomglow")) * doom) * mult("afterglow") * (1.0 + fx("bossglow"))))

func siege_afterglow() -> int:
	return int(round(SIEGE_AFTERGLOW * mult("afterglow")))

func afterglow_for_victory() -> int:
	return int(round(VICTORY_AFTERGLOW * (1.0 + (AFTERGLOW_PER_DOOM + fx("doomglow")) * doom) * mult("afterglow") * (1.0 + fx("winglow"))))

func snapshot() -> Dictionary:
	return {"held": held.duplicate(), "offer": offer.duplicate(), "doom": doom, "rerolls_left": rerolls_left, "phoenix_used": phoenix_used, "drafted": drafted.duplicate(), "nodes": nodes.duplicate(), "picks_left": picks_left, "fork": fork.duplicate(), "route": route, "route_wave": route_wave, "wave_effect": wave_effect, "wave_fx": wave_fx.duplicate()}

func restore(data: Dictionary) -> void:
	held.clear()
	for id in data.get("held", []):
		if CARDS.has(str(id)) and not folded(str(id)):  # folded chips come from the trunk now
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
