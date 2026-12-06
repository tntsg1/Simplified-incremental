extends RefCounted
# Expedition (TODO 444, design/肉鸽跑团模式.md): the tables. Names and numbers are first drafts,
# meant to be edited here and nowhere else.

const WEAPON_SLOTS := 3
const MODULE_SLOTS := 5
const MAX_LEVEL := 5
const CORE_MAX := 100.0
const ROUNDS := 3              # TODO 445: three real scales — the city, Earth's orbits, the inner planets
const ROUND_HP := [1.0, 8.0, 48.0]      # TODO 460/461: each scale's base (a big jump between scales)
# TODO 461 (design/远征难度.md section 8): the waves. Jumping a scale multiplies every gun's and
# planetary gun's hit by the scale's power (the classic scale growth): the new scale's first places
# fall in a shot or two, then each step hardens past it, the colossus is the peak, and the next
# scale's whole wave stands higher (ROUND_HP grows faster than SCALE_POWER).
const SCALE_POWER := [1.0, 4.0, 13.0]
# The threats' number jumps once (city -> Earth's orbits), then barely: the later scales get harder
# by kind and toughness, never by a busier screen.
const COUNT_SCALE := [1.0, 1.6, 1.8]
const FIELD_CAP := 40                   # threats on screen at once, at most (the rest wait)
const EFFECT_CAP := 70                  # effects at once (the classic allows 160)
# Each step along a scale's route multiplies the threats by this, per scale (TODO 461: steeper
# past the city, so a new scale opens easy and climbs fast to its colossus).
const STEP_GROWTH := [1.22, 1.40, 1.45]
const BOSS_STEP := 6                    # the colossus stands one step past the route's last place
const SCALE_NAMES := ["城市", "地球轨道", "内太阳系"]
const ZONES := 10
const START_MONEY := 4

# Weapons: index = the classic weapon (combat.gd WEAPON_MODES), its look and attack come from there.
# dmg/interval are per level 1; each level after multiplies the damage by LEVEL_MULT (TODO 448).
const LEVEL_MULT := 1.45
const STEP_COUNT := 2             # each step along a scale's route: two more threats a fight
const WEAPONS := {
	0: {"name": "导弹炮", "en": "Missile battery", "dmg": 26.0, "interval": .72, "cover": 1, "price": 5,
		"note": "单发追踪，稳定", "weak": "清群慢"},
	4: {"name": "霰弹炮", "en": "Shard cannon", "dmg": 30.0, "interval": 1.5, "cover": 1, "price": 6,
		"note": "锥形散射，一次打多个", "weak": "打 Boss 吃亏"},
	1: {"name": "天基动能棒", "en": "Orbital rod", "dmg": 120.0, "interval": 2.6, "cover": 3, "price": 6,
		"note": "从轨道砸下，单发重伤带小范围", "weak": "射速慢"},
	3: {"name": "引力井", "en": "Gravity well", "dmg": 34.0, "interval": 2.2, "cover": 6, "price": 6,
		"note": "吸住一团再弹开，范围伤害加控场", "weak": "单发伤害低"},
}
const WEAPON_POOL := [0, 4, 1, 3]

# Planetary guns (TODO 461, design/远征难度.md section 8): the classic chapters' bodies (combat.gd
# BODIES[1] Earth's orbits, BODIES[2] the inner planets) as guns of their own. They stand in their
# own sockets (not the gun slots), fire the classic way (fire_body_once), run through the chips
# like any shot, and ride along (shrunk, on the inherited orbit) once the run leaves their scale.
# Level 1..4 = the classic stars 0..3.
const BODY_SLOTS := 2
const BODY_COUNT := [3, 3, 5]           # bodies per scale (combat.gd BODIES)
const BODY_MAX := 4
const BODY_HIT := [0.0, 16.0, 48.0]     # a hit per beat at level 1, by its scale (x the attack's own beats)
const BODY_PRICE := [0, 7, 8]
const BODY_NAMES := {"1:0": "月球", "1:1": "空间站", "1:2": "同步卫星", "2:0": "水星", "2:1": "金星", "2:2": "火星", "2:3": "灶神星", "2:4": "戴森球"}
const BODY_TEXT := {"1:0": "潮汐：一道潮浪推过一片敌人", "1:1": "碎片云：撞碎的残骸一路连锁", "1:2": "感应：电弧在相邻敌人间跳",
	"2:0": "集束：一簇弹头砸向一点", "2:1": "冲击波：环形波一圈圈推开", "2:2": "陨石：从天上砸下几块重石",
	"2:3": "蜂群：一架子微型导弹各找各的", "2:4": "日珥：太阳甩出一道烈焰"}

# Modules (TODO 457, design/模块重做.md section 7): kind = add / mult / rule / econ / skill / kill /
# grow / adj / count (run_card.gd KIND_NAMES); rarity 0 common, 1 uncommon, 2 rare. A shot's damage
# runs through the chips left to right (run_modules.gd pipeline): each "+N" or "×N" chip works on
# the number as it stands, so the order of the chips is a choice.
const MODULES := {
	"warhead": {"name": "加厚弹头", "kind": "add", "rarity": 0, "price": 2, "text": "单发伤害 +12"},
	"overclock": {"name": "超频供能", "kind": "rule", "rarity": 0, "price": 3, "text": "所有炮射速 +25%"},
	"scope": {"name": "校准镜", "kind": "add", "rarity": 0, "price": 2, "text": "打你点名集火的目标，单发 +15"},
	"opener": {"name": "首发", "kind": "count", "rarity": 0, "price": 3, "text": "每门炮每场的前 3 发伤害 ×4"},
	"aftershock": {"name": "余波", "kind": "kill", "rarity": 0, "price": 2, "text": "敌人被击毁时，对周围造成它最大血量 20% 的溅射；Boss 在范围内时也吃一半"},
	"bonds": {"name": "战争债券", "kind": "econ", "rarity": 0, "price": 3, "text": "利息上限 +3"},
	"capacitor": {"name": "储能电容", "kind": "econ", "rarity": 0, "price": 3, "text": "每打完一场，自己的卖价 +1"},
	"scrap": {"name": "废料装甲", "kind": "grow", "rarity": 0, "price": 3, "text": "每在补给站卖掉一块芯片，永久单发 +8"},
	"focus": {"name": "集火协议", "kind": "mult", "rarity": 1, "price": 6, "text": "同一门炮连续命中同一目标，每次 ×1.08，最多 ×1.3，换目标清零"},
	"lone": {"name": "孤炮", "kind": "mult", "rarity": 1, "price": 6, "text": "每个空炮位，伤害 ×1.6"},
	"full": {"name": "满载", "kind": "mult", "rarity": 1, "price": 5, "text": "每装一块模块 +×0.15（5 块 ×1.75）"},
	"chain": {"name": "连锁殉爆", "kind": "kill", "rarity": 1, "price": 6, "text": "敌人被击毁时爆炸，对附近敌人造成它最大血量 35% 的伤害；Boss 在范围内时也吃一半"},
	"lens": {"name": "重力透镜", "kind": "mult", "rarity": 1, "price": 5, "text": "被引力吸住的敌人受到的伤害 ×2.5；没装引力井时每 8 秒自己开一个小井"},
	"echo": {"name": "回响", "kind": "count", "rarity": 1, "price": 6, "text": "每门炮每第 5 发再打一次（命中类芯片再算一遍）"},
	"parallel": {"name": "并联弹丸", "kind": "rule", "rarity": 1, "price": 5, "text": "霰弹炮的每颗弹丸都单独经过命中类芯片（默认只有主弹）"},
	"streak": {"name": "无损连胜", "kind": "grow", "rarity": 1, "price": 6, "text": "每场无损 +×0.2，漏一个就清零"},
	"bounty": {"name": "悬赏单", "kind": "grow", "rarity": 1, "price": 5, "text": "每场标记一种敌人，击毁它永久单发 +3"},
	"actuary": {"name": "精算芯片", "kind": "mult", "rarity": 1, "price": 5, "text": "手里每 10 战备点 +×0.15"},
	"relay": {"name": "继电器", "kind": "adj", "rarity": 2, "price": 8, "text": "复制右边那块芯片"},
	"devour": {"name": "熔断吞噬", "kind": "grow", "rarity": 2, "price": 8, "text": "每场开始吞掉右边那块芯片，把它卖价 ×2 永久加到自己的单发伤害"},
	"resonator": {"name": "共振器", "kind": "rule", "rarity": 2, "price": 8, "text": "所有“每第 N 发”的计数少 1"},
	"gravshot": {"name": "引力弹", "kind": "rule", "rarity": 2, "price": 8, "text": "导弹命中处生成 0.8 秒小引力（算被吸住）"},
	"dash": {"name": "量子穿梭", "kind": "skill", "rarity": 1, "price": 6, "text": "主动：核心量子跃迁，2.5 秒内漏怪不扣血，并冲击全场敌人。冷却 20 秒"},
	"salvo": {"name": "过载齐射", "kind": "skill", "rarity": 1, "price": 6, "text": "主动：5 秒内所有武器射速 ×3，之后 3 秒射速减半。冷却 30 秒"},
}
const MODULE_POOL := ["warhead", "overclock", "scope", "opener", "aftershock", "bonds", "capacitor", "scrap",
	"focus", "lone", "full", "chain", "lens", "echo", "parallel", "streak", "bounty", "actuary", "dash", "salvo",
	"relay", "devour", "resonator", "gravshot"]
const RARITY_WEIGHT := [60.0, 32.0, 8.0]   # a supply stop's odds for each rarity (shared by its modules)
const RETIRED := {"salvage": 4}            # modules taken out: an old run holding one gets this back
# The numbers.
const WARHEAD := 12.0
const SCOPE := 15.0
const OPENER_SHOTS := 3
const OPENER_MULT := 4.0
const AFTERSHOCK := .2
const CHAIN := .35
const BOSS_SPLASH := .5      # a kill's blast (aftershock, chain) with the colossus in reach: it takes this share
const BONDS_CAP := 3
const SCRAP_STEP := 8.0
const FOCUS_STEP := 1.08
const FOCUS_MAX := 1.3
const LONE_STEP := 1.6
const FULL_STEP := .15
const LENS_MULT := 2.5
const ECHO_EVERY := 5
const STREAK_STEP := .2
const BOUNTY_STEP := 3.0
const ACTUARY_STEP := .15
const ACTUARY_PER := 10
const GRAVSHOT_TIME := .8
const GRAVSHOT_REACH := 70.0
const SKILL_COOLDOWN := {"dash": 20.0, "salvo": 30.0}
const DASH_TIME := 2.5
const SALVO_TIME := 5.0
const SALVO_SLUMP := 3.0

# The route (TODO 445): each scale's ten places, from the zone chart, lie on a path read across the
# chart — one place, then four forks of two, then one, then the colossus. Each fight won picks one
# of the next two. BLINDS keeps its name: the kinds of fight on the route.
const BLINDS := {
	"small": {"name": "普通战", "cash": 2, "hp": 1.0, "count": 0},
	"big": {"name": "精英战", "cash": 4, "hp": 1.5, "count": 3},
	"boss": {"name": "巨型威胁", "cash": 5, "hp": 2.0, "count": 0},
}
const PATH_LAYERS := [1, 2, 2, 2, 2, 1]   # places per step before the colossus (10 in all)
const LAYER_RAMP := .2           # each step along a scale's route: enemies +20% health
const ELITE_FORK := .6           # a fork of two: chance one of them is an elite fight
const PLAIN_TAG := .5            # a plain fight's chance of carrying a bonus (an elite always does)
# Where each scale's ten places sit on the zone chart (x, z of zone_map.gd's anchors), to order the
# route across the chart so its lines do not tangle.
const CHART := [
	[Vector2(0.00, 0.00), Vector2(-5.00, 3.20), Vector2(-1.00, -6.00), Vector2(5.50, -4.00), Vector2(-6.00, -3.00), Vector2(7.00, 5.00), Vector2(4.00, 2.50), Vector2(8.00, -1.00), Vector2(-8.00, 6.00), Vector2(1.00, 8.00)],
	[Vector2(1.43, 0.44), Vector2(0.25, 1.30), Vector2(-1.00, 2.58), Vector2(-1.15, 2.16), Vector2(3.24, -3.94), Vector2(-6.60, 0.00), Vector2(8.54, 0.84), Vector2(1.44, 8.46), Vector2(9.60, 1.00), Vector2(5.50, -5.50)],
	[Vector2(0.00, 0.00), Vector2(1.03, 1.61), Vector2(-3.15, 1.49), Vector2(-1.35, -4.19), Vector2(-4.49, -1.68), Vector2(5.62, -1.04), Vector2(5.97, -1.04), Vector2(7.43, 5.08), Vector2(-4.22, -7.50), Vector2(5.97, -7.26)],
]
const CLEAN_CASH := 1            # a fight won without the core taking a hit
# A fight's bonus for winning it (shown on the chart before choosing).
const TAGS := {
	"coupon": {"name": "优惠券", "text": "这次补给站：第一件东西免费"},
	"cash": {"name": "战备补给", "text": "立刻 +8 战备点"},
	"repair": {"name": "抢修", "text": "核心立刻 +30"},
	"module": {"name": "模块空投", "text": "立刻白送一个随机模块（槽满则换成 +6 战备点）"},
	"upgrade": {"name": "火力校准", "text": "随机一门炮立刻升一级"},
}
const TAG_POOL := ["coupon", "cash", "repair", "module", "upgrade"]
const TRAITS := {
	"rain": {"name": "陨石雨", "text": "数量多、血量少"},
	"iron": {"name": "铁陨石", "text": "装甲多，又硬又慢"},
	"mixed": {"name": "混编", "text": "普通"},
}

# Boss rules: one at random each scale, shown on the boss card from the start.
const RULES := {
	"armor": {"name": "重装甲", "text": "单发伤害低于门槛的攻击无效（城市 42、地球轨道 134、内太阳系 378）", "counters": "高射速、低单发"},
	"split": {"name": "分裂护盾", "text": "每掉 15% 血分出 3 个护卫，护卫活着时它受到的伤害 -70%", "counters": "纯单体"},
	"jam": {"name": "信号干扰", "text": "它活着时，主动技能冷却翻倍", "counters": "技能爆发"},
	"short": {"name": "断路", "text": "每 10 秒随机一块模块芯片断电 5 秒（先闪 1 秒预警）", "counters": "吞噬、继电器、单块核心件"},
	"brace": {"name": "迎击护甲", "text": "每门炮每 10 秒的前 3 发打在它身上无效", "counters": "首发"},
	"inert": {"name": "惰性残骸", "text": "它身边被击毁的敌人不触发任何“击毁时”效果", "counters": "引力（余波、殉爆）"},
	"phase": {"name": "相位漂移", "text": "每 8 秒相位跳动一次：对它的连续命中层数清零，集火标记失效", "counters": "集火协议、校准镜"},
	"tax": {"name": "吞金", "text": "战斗中每漏一个敌人，偷走 2 战备点", "counters": "吃钱"},
}
const RULE_POOL := ["armor", "split", "jam", "short", "brace", "inert", "phase", "tax"]
const SHORT_EVERY := 10.0
const SHORT_TIME := 5.0
const SHORT_WARN := 1.0
const BRACE_EVERY := 10.0
const BRACE_SHOTS := 3
const INERT_REACH := 220.0
const PHASE_EVERY := 8.0
const TAX := 2

# Money (战备点).
const INTEREST_STEP := 5
const INTEREST_CAP := 3
const INTEREST_CAP_BONDS := INTEREST_CAP + BONDS_CAP
const REFRESH_BASE := 2
const REPAIR_PRICE := 4
const REPAIR_AMOUNT := 30.0
const UPGRADE_PRICE := 5        # + 3 per level already held
const SHOP_ITEMS := 3            # cards on offer at each supply stop (+ two crates + one order)

# Supply crates (TODO 446): bought, opened on the spot, one of three taken.
const PACKS := {
	"weapon": {"name": "武器补给箱", "price": 5, "text": "打开后从 3 门炮或升级里挑 1 个"},
	"module": {"name": "模块补给箱", "price": 5, "text": "打开后从 3 个模块里挑 1 个"},
}
# Standing orders (TODO 446): one on offer each scale, kept for the rest of the run.
const ORDERS := {
	"slot_gun": {"name": "扩建炮位", "price": 9, "text": "武器槽 +1"},
	"slot_chip": {"name": "扩容芯片槽", "price": 8, "text": "模块槽 +1"},
	"discount": {"name": "补给折扣", "price": 7, "text": "补给站的东西都便宜 1 点"},
	"reroll": {"name": "常备刷新", "price": 6, "text": "每次刷新的起价降到 1"},
	"interest": {"name": "高息债券", "price": 7, "text": "利息上限 +2"},
	"armor": {"name": "加固核心", "price": 8, "text": "核心上限 +25，并立刻修满"},
}
const ORDER_POOL := ["slot_gun", "slot_chip", "discount", "reroll", "interest", "armor"]

# Fights.
const FIGHT_COUNT := 15          # threats in a fight (the elite fight adds its BLINDS count)
const FIGHT_SECONDS := 28.0      # the spawn window; the fight ends with the last threat down
const ENEMY_HP := 45.0           # the starting gun takes a plain one in two shots (TODO 448)
const ELITE_EVERY := 5           # the elite fight: every this many threats is a heavy
# The colossus: BOSS_HP x its scale's base x STEP_GROWTH^BOSS_STEP x the boss fight's 2 (TODO 460:
# the city's comes to about 15000, as tuned for TODO 457).
const BOSS_HP := 1600.0
const BOSS_ROUND := [.95, 1.0, 1.0]     # (TODO 461 city wall: the city colossus a notch lower; the later scales as tuned)
# Heavy armour (the boss rule): a shot under this much glances off, by scale — fixed, as it was
# before the colossus got tougher (4200 x the scale's old boss multiplier x 1%).
const ARMOR_FLOOR := [42.0, 134.4, 378.0]
const BOSS_WINDOW := 75.0
const KILL_STEP := 12             # the cash-out pays 1 for every this many threats shot down…
const KILL_CAP := 3               # …up to this much a fight
const REWINDS := 3               # (TODO 454, user 12-05) a lost fight runs time back and is fought again, 3 times a run
const BOSS_CRASH := 25.0         # the boss reaching the core: this much, + CRASH_LEFT x its health left
const CRASH_LEFT := 50.0
const LEAK := {"swarm": 3.0, "armored": 5.0, "elite": 9.0, "escort": 4.0, "rain": 2.0}
const RAIN_HP := .15              # the boss's meteor rain: each fragment, of a guard's health

static func level_mult(level: int) -> float:
	return pow(LEVEL_MULT, maxi(0, level - 1))

static func weapon_name(index: int) -> String:
	return str(WEAPONS[index].name)

static func weapon_price(index: int) -> int:
	return int(WEAPONS[index].price)

static func module_price(id: String) -> int:
	return int(MODULES[id].price)

static func upgrade_price(level: int) -> int:
	return UPGRADE_PRICE + 3 * (level - 1)
