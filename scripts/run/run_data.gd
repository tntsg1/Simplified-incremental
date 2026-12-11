extends RefCounted
# Expedition (TODO 444, design/肉鸽跑团模式.md): the tables. Names and numbers are first drafts,
# meant to be edited here and nowhere else.

const WEAPON_SLOTS := 3
const MODULE_SLOTS := 5
const MAX_LEVEL := 5
const CORE_MAX := 100.0
const ROUNDS := 10             # TODO 468: the campaign's ten scales (445 had the first three: the city, Earth's orbits, the inner planets)
# TODO 460/461: each scale's base (a big jump between scales). TODO 468: the first three as tuned; the
# seven after keep climbing a little faster than the guns' scale power (design/远征难度.md section 13).
const ROUND_HP := [1.0, 8.0, 48.0, 240.0, 1150.0, 5700.0, 28000.0, 137000.0, 672000.0, 3200000.0]
# TODO 461 (design/远征难度.md section 8): the waves. Jumping a scale multiplies every gun's and
# planetary gun's hit by the scale's power (the classic scale growth): the new scale's first places
# fall in a shot or two, then each step hardens past it, the colossus is the peak, and the next
# scale's whole wave stands higher (ROUND_HP grows faster than SCALE_POWER).
const SCALE_POWER := [1.0, 4.0, 13.0, 43.0, 140.0, 460.0, 1500.0, 4900.0, 16000.0, 52000.0]
# The threats' number jumps once (city -> Earth's orbits), then barely: the later scales get harder
# by kind and toughness, never by a busier screen.
const COUNT_SCALE := [1.0, 1.6, 1.8, 1.9, 2.0, 2.0, 2.1, 2.1, 2.2, 2.2]
const FIELD_CAP := 120                  # threats on screen at once, at most (the rest wait) (TODO 505: 40 -> 80; TODO 507: 120)
const EFFECT_CAP := 70                  # effects at once (the classic allows 160)
# Each step along a scale's route multiplies the threats by this, per scale (TODO 461: steeper
# past the city, so a new scale opens easy and climbs fast to its colossus).
const STEP_GROWTH := [1.22, 1.40, 1.45, 1.45, 1.45, 1.45, 1.5, 1.5, 1.5, 1.5]   # (TODO 462: Earth orbit eased, 1.40 -> 1.35; TODO 484: tightened again, back to 1.40)
const BOSS_STEP := 6                    # the colossus stands one step past the route's last place
const SCALE_NAMES_ZH := ["城市", "地球轨道", "内太阳系", "外太阳系", "奥尔特云", "恒星邻域", "银河系", "超星系团", "可观测宇宙", "宇宙膜"]
const ZONES := 10
const START_MONEY := 6

# Weapons: index = the classic weapon (combat.gd WEAPON_MODES), its look and attack come from there.
# dmg/interval are per level 1; each level after multiplies the damage by LEVEL_MULT (TODO 448).
const LEVEL_MULT := 1.45
# TODO 507 / 510 (the user: "more of them, any fight can be lost" — then, stuck at the city's second place: "I
# must be able to win it"): the threats a fight by its step along the scale's route, before the elite fight's
# extra and COUNT_SCALE. The first places fewer than before (a new player with the starting guns wins them), the
# last ones many more (a real fight before the colossus).
const STEP_COUNTS := [24, 32, 44, 66, 100, 140]
# ... and past the city the last places' threats tougher too, by step (the guard fights the colossus brings keep theirs).
const STEP_HP_LATE := [1.0, 1.0, 1.1, 1.35, 1.7, 2.1]
const STEP_COUNTS_CITY := [24, 28, 34, 40, 46, 54]   # (the city, a new player's first scale: its last places gentler)
# TODO 525: these tables are read in the game's language: each NAME_ZH keeps the Chinese (the key),
# the table of the same name is its translated copy, rebuilt by relocalize() when the language changes.
static var WEAPONS = localized(WEAPONS_ZH)
static var MODULES = localized(MODULES_ZH)
static var BODY_NAMES = localized(BODY_NAMES_ZH)
static var BODY_TEXT = localized(BODY_TEXT_ZH)
static var RULES = localized(RULES_ZH)
static var SCALE_NAMES = localized(SCALE_NAMES_ZH)
static var TAGS = localized(TAGS_ZH)
static var PACKS = localized(PACKS_ZH)
static var ORDERS = localized(ORDERS_ZH)
static var RUNGS = localized(RUNGS_ZH)
static var FLEET_TEXT = localized(FLEET_TEXT_ZH)
static var LINEAGE = localized(LINEAGE_ZH)
static var BODY_CAT_NAMES = localized(BODY_CAT_NAMES_ZH)
static var TRAITS = localized(TRAITS_ZH)
static var FLEETS = localized(FLEETS_ZH)
static var STAKES = localized(STAKES_ZH)
static var BLINDS = localized(BLINDS_ZH)
static var MARKET = localized(MARKET_ZH)

const WEAPONS_ZH := {
	0: {"name": "导弹炮", "en": "Missile battery", "dmg": 26.0, "interval": .72, "cover": 1, "price": 5,
		"note": "每次发射一枚追踪导弹", "weak": "清理敌群较慢"},
	4: {"name": "霰弹炮", "en": "Shard cannon", "dmg": 30.0, "interval": 1.5, "cover": 1, "price": 6,
		"note": "向锥形范围内散射弹丸，可同时攻击多个敌人", "weak": "对 Boss 效果较差"},
	1: {"name": "天基动能棒", "en": "Orbital rod", "dmg": 120.0, "interval": 2.6, "cover": 3, "price": 6,
		"note": "从轨道发射动能棒，造成高额单发伤害和小范围伤害", "weak": "射速慢"},
	3: {"name": "引力井", "en": "Gravity well", "dmg": 34.0, "interval": 2.2, "cover": 6, "price": 6,
		"note": "吸引一群敌人后将其弹开，造成范围伤害并控制敌人", "weak": "单发伤害低"},
	# TODO 462: four of the campaign's chapter guns, fired by the classic code (combat.gd fire_special).
	2: {"name": "质量投射器", "en": "Mass driver", "dmg": 48.0, "interval": 1.6, "cover": 3, "price": 6,
		"note": "沿直线贯穿敌人，每贯穿一个敌人，伤害减少 12%", "weak": "无法攻击弹道外的敌人"},
	5: {"name": "轨道弹弓", "en": "Orbital slingshot", "dmg": 19.0, "interval": 1.2, "cover": 6, "price": 6,
		"note": "质量块绕核心旋转三圈蓄力后发射，落点溅射伤害减半；点击旋转中的质量块或按空格可提前发射", "weak": "蓄力时间长"},
	6: {"name": "共振瓦解炮", "en": "Resonance breaker", "dmg": 34.0, "interval": 1.4, "cover": 2, "price": 6,
		"note": "连续发射四次脉冲，叠加疲劳层数；达到 10 层时触发崩解，造成 5 倍伤害并波及周围敌人", "weak": "切换目标后层数清零"},
	9: {"name": "空间折叠装置", "en": "Fold engine", "dmg": 40.0, "interval": 2.4, "cover": 4, "price": 6,
		"note": "将最接近核心的敌群折回半程；无法击退 Boss，改为造成 1.5 倍伤害", "weak": "伤害低"},
}
const WEAPON_POOL := [0, 4, 1, 3, 2, 5, 6, 9]
# Each gun's own classic look where it is not the rooftop's (combat.gd BODIES [chapter, slot]): a
# campaign body whose outline says what the gun does, every one unlike the round rooftop guns —
# the far quasar's two straight jets for the driver (a line through), Alpha Centauri's three stars
# for the slingshot (a mass in orbit), Sirius's five clean points for the breaker (a burst), the
# Great Attractor's crossing rays for the fold (space drawn in).
const GUN_LOOK := {2: Vector2i(8, 2), 5: Vector2i(5, 0), 6: Vector2i(5, 1), 9: Vector2i(7, 4)}

# Planetary guns (TODO 461, design/远征难度.md section 8): the classic chapters' bodies (combat.gd
# BODIES[1] Earth's orbits, BODIES[2] the inner planets) as guns of their own. They stand in their
# own sockets (not the gun slots), fire the classic way (fire_body_once), run through the chips
# like any shot, and ride along (shrunk, on the inherited orbit) once the run leaves their scale.
# Level 1..4 = the classic stars 0..3.
const BODY_SLOTS := 2
# TODO 468: the campaign's bodies of every scale, the few worth having (each unlike the others in its
# scale: one of each look, one of each attack; the classic's other bodies stay in the campaign). The
# slot numbers are combat.gd BODIES[scale][slot]; the scales 1 and 2 keep all they had; the last scale's six are one look (calabi), so it keeps one.
const BODY_PICK := [[], [0, 1, 2], [0, 1, 2, 3, 4], [0, 1, 3, 4], [0, 1, 2, 3], [0, 1, 3, 4], [0, 1, 3, 5], [0, 2, 4, 5], [0, 2, 3, 4], [0]]
const BODY_MAX := 4
const BODY_HIT := [0.0, 16.0, 48.0, 64.0, 80.0, 96.0, 112.0, 128.0, 144.0, 160.0]   # a hit per beat at level 1, by its scale (x the attack's own beats)
const BODY_PRICE := [0, 7, 8, 8, 9, 9, 10, 10, 11, 11]
const BODY_NAMES_ZH := {"1:0": "月球", "1:1": "空间站", "1:2": "同步卫星", "2:0": "水星", "2:1": "金星", "2:2": "火星", "2:3": "灶神星", "2:4": "戴森球",
	"3:0": "木星", "3:1": "土星", "3:3": "海王星", "3:4": "冥王星",
	"4:0": "旅行者 1 号", "4:1": "塞德娜", "4:2": "海尔－波普彗星", "4:3": "太阳引力透镜",
	"5:0": "半人马座 α", "5:1": "天狼星", "5:3": "织女星", "5:4": "大角星",
	"6:0": "参宿四", "6:1": "蟹状星云脉冲星", "6:3": "大麦哲伦云", "6:5": "银心黑洞",
	"7:0": "仙女座星系", "7:2": "室女座星系团", "7:4": "巨引源", "7:5": "拉尼亚凯亚",
	"8:0": "斯隆长城", "8:2": "极远类星体", "8:3": "宇宙微波背景", "8:4": "宇宙微波背景冷斑",
	"9:0": "第五维"}
const BODY_TEXT_ZH := {"1:0": "潮汐：潮浪推过敌群", "1:1": "碎片云：残骸碰撞造成连锁伤害", "1:2": "感应：电弧在相邻敌人间传导",
	"2:0": "集束：多枚弹头集中攻击", "2:1": "冲击波：多道环形冲击波向外扩散", "2:2": "陨石：投射多块陨石",
	"2:3": "蜂群：多枚导弹独立追踪", "2:4": "日珥：发射太阳烈焰",
	"3:0": "重力井：聚集敌人后将其弹开", "3:1": "光环：环形冲击波向外扩散", "3:3": "涡旋：旋转涡流聚敌并持续伤害", "3:4": "双星链球：两颗相连星体扫过敌群",
	"4:0": "金唱片：信号沿轴线往返扫描", "4:1": "冰核震：冲击波震开范围内敌人", "4:2": "彗尾：投射多块冰晶", "4:3": "引力透镜：提高范围内敌人所受伤害",
	"5:0": "三体：三颗恒星扫过敌群", "5:1": "猎犬：电弧在敌人之间传导", "5:3": "织机：网住敌人后收紧", "5:4": "星震：冲击波震开范围内敌人",
	"6:0": "红巨星震：冲击波震开范围内敌人", "6:1": "脉冲串：沿直线连续发射脉冲", "6:3": "麦哲伦：投射多块重石", "6:5": "黑洞：聚集大量敌人后将其弹开",
	"7:0": "蜂群：多枚导弹独立追踪", "7:2": "坠落：一圈星系向一点坠落并合并", "7:4": "引力：聚集大量敌人后将其弹开", "7:5": "超星系团震：冲击波震开敌群",
	"8:0": "长城：能量墙拦路，穿过时受伤", "8:2": "类星体喷流：两道喷流贯穿敌群", "8:3": "背景辐射：辐射环向外扩散", "8:4": "冷斑：聚集大量敌人后将其弹开",
	"9:0": "时间场：降低范围内敌人的速度"}

# Modules (TODO 457, design/模块重做.md section 7): kind = add / mult / rule / econ / skill / kill /
# grow / adj / count (run_card.gd KIND_NAMES); rarity 0 common, 1 uncommon, 2 rare. A shot's damage
# runs through the chips left to right (run_modules.gd pipeline): each "+N" or "×N" chip works on
# the number as it stands, so the order of the chips is a choice.
const MODULES_ZH := {
	"warhead": {"name": "加厚弹头", "kind": "add", "rarity": 0, "price": 2, "text": "单发伤害 +16"},
	"overclock": {"name": "超频供能", "kind": "rule", "rarity": 0, "price": 3, "text": "所有炮射速 +25%"},
	"scope": {"name": "校准镜", "kind": "add", "rarity": 0, "price": 2, "text": "攻击手动标记的集火目标时，单发伤害 +20"},
	"opener": {"name": "首发", "kind": "count", "rarity": 0, "price": 3, "text": "每场战斗中，每门炮的前 3 发伤害 ×4"},
	"aftershock": {"name": "余波", "kind": "kill", "rarity": 0, "price": 2, "text": "敌人被击毁时，对周围敌人造成溅射伤害，伤害为被击毁敌人最大生命值的 25%；范围内的 Boss 受到一半溅射伤害"},
	"bonds": {"name": "战争债券", "kind": "econ", "rarity": 0, "price": 3, "text": "利息上限 +3"},
	"capacitor": {"name": "储能电容", "kind": "econ", "rarity": 0, "price": 3, "text": "每场战斗结束后，本模块的售价 +1"},
	"scrap": {"name": "废料装甲", "kind": "grow", "rarity": 0, "price": 3, "text": "每在补给站出售一个芯片，永久增加 10 点单发伤害"},
	"focus": {"name": "集火协议", "kind": "mult", "rarity": 1, "price": 6, "text": "同一门炮连续命中同一目标时，伤害每次 ×1.08，最多 ×1.5；切换目标后倍率重置"},
	"lone": {"name": "孤炮", "kind": "mult", "rarity": 1, "price": 6, "text": "每个空炮位使伤害 ×1.6"},
	"full": {"name": "满载", "kind": "mult", "rarity": 1, "price": 5, "text": "每安装一个模块，伤害倍率 +0.2（安装 5 个时为 ×2.0）"},
	"chain": {"name": "连锁殉爆", "kind": "kill", "rarity": 1, "price": 6, "text": "敌人被击毁时发生爆炸，对附近敌人造成相当于被击毁敌人最大生命值 45% 的伤害；范围内的 Boss 受到一半爆炸伤害"},
	"lens": {"name": "重力透镜", "kind": "mult", "rarity": 1, "price": 5, "text": "被引力吸引的敌人受到的伤害 ×2.5；未安装引力井时，每 8 秒生成一个小型引力井"},
	"echo": {"name": "回响", "kind": "count", "rarity": 1, "price": 6, "text": "每门炮每第 5 发额外发射一次，并再次计算命中类芯片效果"},
	"parallel": {"name": "并联弹丸", "kind": "rule", "rarity": 1, "price": 5, "text": "霰弹炮的每颗弹丸均触发命中类芯片效果（默认仅主弹触发）"},
	"streak": {"name": "无损连胜", "kind": "grow", "rarity": 1, "price": 6, "text": "每场无损战斗使伤害倍率 +0.2（最高 ×2.4），漏过一个敌人即清除加成"},
	"bounty": {"name": "悬赏单", "kind": "grow", "rarity": 1, "price": 5, "text": "每场战斗标记一种敌人，每击毁一个该类敌人，永久增加 2 点单发伤害"},
	"actuary": {"name": "精算芯片", "kind": "mult", "rarity": 1, "price": 5, "text": "每持有 10 战备点，伤害倍率 +0.2"},
	"relay": {"name": "继电器", "kind": "adj", "rarity": 2, "price": 8, "text": "复制右侧芯片的效果"},
	"devour": {"name": "熔断吞噬", "kind": "grow", "rarity": 2, "price": 8, "text": "每场战斗开始时移除右侧芯片，将其售价的 2 倍永久计入本芯片的单发伤害加成"},
	"resonator": {"name": "共振器", "kind": "rule", "rarity": 2, "price": 8, "text": "所有每第 N 发触发的效果，所需发射次数减少 1"},
	"gravshot": {"name": "引力弹", "kind": "rule", "rarity": 2, "price": 8, "text": "导弹命中时生成持续 0.8 秒的小型引力场，范围内敌人视为被引力吸引"},
	# TODO 474: the chips that gamble. Each rolls its chance and has a floor: after `n` misses in a
	# row the next one lands. The card says the expected worth ("expect"); the counter shows the floor.
	"gambler": {"name": "赌徒弹头", "kind": "gamble", "rarity": 1, "price": 5, "text": "每发25%概率伤害×3", "expect": "伤害 +58% 保底 6"},
	"roulette": {"name": "轮盘", "kind": "gamble", "rarity": 1, "price": 5, "text": "开场50%单炮射速+60%", "expect": "全炮 +11% 保底 2"},
	"lottery": {"name": "彩票", "kind": "gamble", "rarity": 2, "price": 7, "text": "Boss 战开始时抽奖", "expect": "输出 +15% 保底 2"},
	"fuse": {"name": "盲盒引信", "kind": "gamble", "rarity": 0, "price": 3, "text": "击毁敌人20%概率爆炸", "expect": "约 27% 保底 5"},
	"dice": {"name": "掷骰", "kind": "gamble", "rarity": 0, "price": 3, "text": "击毁敌人5%概率+1点", "expect": "百次 +6 点 保底 40"},
	"jackpot": {"name": "彩金", "kind": "gamble", "rarity": 1, "price": 4, "text": "胜利时25%概率+6点", "expect": "每场 +2 点 保底 4"},
	# TODO 478: the engine chips: a multiplier that only grows, with no ceiling (rarity 3 is the legendary).
	"breeder": {"name": "增殖炉", "kind": "grow", "rarity": 2, "price": 8, "text": "每击毁 1 个敌人，单发伤害倍率永久 +0.0025"},
	"profit": {"name": "利润炉", "kind": "grow", "rarity": 2, "price": 8, "text": "每花费 1 点战备点，所有炮的射速永久 +1%"},
	"compound": {"name": "复利装药", "kind": "grow", "rarity": 3, "price": 10, "text": "每获胜一场，单发伤害倍率永久 ×1.03。获得芯片时，按之前胜场的一半计算初始加成，胜场数向下取整。"},
	"overflow": {"name": "溢流", "kind": "rule", "rarity": 3, "price": 10, "text": "击毁敌人时，多余的伤害传给最近的存活敌人，最多传递 4 次。不受惰性残骸规则影响。"},
	"dash": {"name": "量子穿梭", "kind": "skill", "rarity": 1, "price": 6, "text": "主动：核心进行量子跃迁，2.5 秒内敌人漏过时核心不受伤，并冲击全场敌人。冷却 20 秒"},
	"salvo": {"name": "过载齐射", "kind": "skill", "rarity": 1, "price": 6, "text": "主动：5 秒内所有武器射速 ×3，之后 3 秒射速减半。冷却 30 秒"},
	# TODO 480 (design/远征长线内容.md 2.2, batch 1): money into the fight, and the chips that break a rule.
	"teardown": {"name": "拆解回炉", "kind": "grow", "rarity": 2, "price": 8, "text": "每拆解一门炮，所有炮的单发伤害倍率永久 ×1.06，最多触发 7 次。"},
	"reserve": {"name": "战备引擎", "kind": "econ", "rarity": 1, "price": 5, "text": "每持有 10 点战备点，所有炮射速 +10%，最多 +60%。每场战斗开始时扣除 10% 的战备点，扣除量向下取整。"},
	"convert": {"name": "军需转化", "kind": "grow", "rarity": 1, "price": 5, "text": "结算时，每 1 点击落奖励转为 6 点永久单发伤害。每个尺度最多转化 30 点，其余奖励仍以战备点发放。"},
	"depot": {"name": "轨道补给", "kind": "econ", "rarity": 0, "price": 3, "text": "每装备一门天体炮，补给站刷新费用 -1，最低为 1 点。"},
	"waiver": {"name": "豁免令", "kind": "rule", "rarity": 3, "price": 10, "text": "无视一条 Boss 附加规则；该 Boss 生命值 +30%"},
	"swap": {"name": "算力转换", "kind": "adj", "rarity": 2, "price": 8, "text": "将左侧相邻加法芯片的伤害加成转为射速。每 10 点单发伤害加成使所有炮射速 +10%，最多 +150%。"},
	"pledge": {"name": "抵押防线", "kind": "rule", "rarity": 2, "price": 9, "text": "敌人突破防线时，扣除 3 点战备点，不足部分扣除核心生命值。同时对全场敌人造成突破者最大生命值 25% 的伤害，对 Boss 的伤害最多为其最大生命值的 2%。冷却 1 秒，每场最多触发 8 次。"},
	# TODO 480 (batch 2): the planetary guns' bonds.
	"lineage": {"name": "星体谱系", "kind": "body", "rarity": 2, "price": 8, "text": "每装备一种类型的天体炮，主炮获得一种加成。相同类型不重复生效。"},
	"kin": {"name": "同类共鸣", "kind": "body", "rarity": 1, "price": 6, "text": "装备 2 门同类天体炮时，所有主炮单发伤害 ×1.6；装备 3 门同类天体炮时 ×2.2。装备至少 2 门且类型各不相同时 ×1.15。"},
	"charge": {"name": "天体充能", "kind": "adj", "rarity": 1, "price": 5, "text": "天体炮每次开火，为左侧相邻的回响或首发芯片增加 1 次计数。若左侧没有这两种芯片，则主炮下一发伤害 ×1.15，最多叠加 4 层。每秒最多触发 4 次。"},
}
const MODULE_POOL := ["warhead", "overclock", "scope", "opener", "aftershock", "bonds", "capacitor", "scrap",
	"focus", "lone", "full", "chain", "lens", "echo", "parallel", "streak", "bounty", "actuary", "dash", "salvo",
	"relay", "devour", "resonator", "gravshot",
	"gambler", "roulette", "lottery", "fuse", "dice", "jackpot",
	"breeder", "profit", "compound", "overflow",
	"teardown", "reserve", "convert", "depot", "waiver", "swap", "pledge",
	"lineage", "kin", "charge"]
const RARITY_WEIGHT := [60.0, 32.0, 8.0, 3.0]   # a supply stop's odds for each rarity (shared by its modules)
const RETIRED := {"salvage": 4}            # modules taken out: an old run holding one gets this back
# The numbers.
const WARHEAD := 16.0
const SCOPE := 20.0
const OPENER_SHOTS := 3
const OPENER_MULT := 4.0
const AFTERSHOCK := .25
const CHAIN := .45
const BOSS_SPLASH := .5      # a kill's blast (aftershock, chain) with the colossus in reach: it takes this share
const BONDS_CAP := 3
const SCRAP_STEP := 10.0
const FOCUS_STEP := 1.08
const FOCUS_MAX := 1.5
const LONE_STEP := 1.6
const FULL_STEP := .2
const LENS_MULT := 2.5
const ECHO_EVERY := 5
const STREAK_STEP := .2
const STREAK_MAX := 1.4      # the streak tops out at ×2.4 (TODO 462)
const BOUNTY_STEP := 2.0   # (TODO 505: twice the threats, half a kill each: 4 -> 2)
const ACTUARY_STEP := .2
const ACTUARY_PER := 10
const GRAVSHOT_TIME := .8
const GRAVSHOT_REACH := 70.0
# The gambling chips' numbers: the chance, the floor (misses in a row before a sure one), what it gives.
const GAMBLE := {
	"gambler": {"p": .25, "n": 6, "mult": 3.0},
	"roulette": {"p": .5, "n": 2, "rate": 1.6},
	"lottery": {"n": 2, "jackpot": 3.0, "jackpot_time": 15.0, "rate": 1.6, "rate_time": 20.0, "heal": 10.0},
	"fuse": {"p": .2, "n": 5},
	"dice": {"p": .05, "n": 40, "cash": 1},   # (TODO 505: twice the kills: 10% -> 5%, the floor 20 -> 40)
	"jackpot": {"p": .25, "n": 4, "cash": 6},
}

static func gamble_rate(p: float, n: int) -> float:
	# How often a chance of p with a floor of n misses really lands: 1 / (the mean run to a hit).
	return p / (1.0 - pow(1.0 - p, n + 1))

# The engine chips' numbers. compound (settled by the user): the multiplier a won fight gives (x1.03), and
# the share of the fights already won that a chip picked up late is credited with at once (half, rounded down).
const ENGINE := {
	"breeder": {"step": .0025},   # (TODO 505: twice the kills: .005 -> .0025)
	"profit": {"step": .01},
	"compound": {"rate": 1.03, "back_fill": .5},
	"overflow": {"hops": 4},
	# TODO 480 (batch 1)
	"teardown": {"rate": 1.06, "max": 7},                       # true compound: (1 + grow) x 1.06 a gun broken up
	"reserve": {"per": 10, "step": .10, "max": 6, "tithe": .10},  # +10% fire rate for each 10 points held, up to +60%; 10% taken at each fight
	"convert": {"per": 6, "quota": 30},                         # a bounty point turned into +6 a shot, 30 a scale at most
	"swap": {"per": 10.0, "step": .10},                         # the added shot turned into fire rate: +10% for each 10
	"pledge": {"cost": 3, "share": .25, "boss_cap": .02, "max": 8, "cool": 1.0},
	"waiver": {"boss_hp": 1.3},
	# TODO 480 (batch 2)
	"kin": {"one": 1.15, "two": 1.6, "three": 2.2},
	"charge": {"mult": 1.15, "stacks": 4, "per_second": 4},
}
# The lineage chip (design 2.4): what each kind of planetary gun held gives the guns, once a kind.
const LINEAGE_ZH := {
	"rock": {"op": "+", "v": 20.0, "text": "单发伤害 +20"},
	"giant": {"rate": .20, "text": "射速 +20%"},
	"made": {"skill_cd": .75, "text": "主动技能冷却 -25%"},
	"star": {"op": "×", "v": 1.25, "text": "单发伤害 ×1.25"},
	"dense": {"op": "×", "v": 1.25, "boss": true, "text": "对 Boss 的单发伤害 ×1.25"},
	"galaxy": {"blast": 1.3, "text": "击毁敌人时，爆炸半径 +30%"},
	"cosmos": {"op": "×", "v": 2.0, "first": 5, "text": "每场战斗中，每门炮的前 5 发伤害 ×2"},
}
const BODY_CAT_NAMES_ZH := {"rock": "岩质", "giant": "外行星", "made": "人造物", "star": "恒星", "dense": "致密天体", "galaxy": "星系", "cosmos": "宇宙结构"}
const OLD_BODY := .12              # a supply stop's chance that one shelf card is a planetary gun of an earlier scale
const CITY_SUPPORT_MULT := 1.0     # the celestial fleet's gun in the city: its hit x this (a lever for the bots)
const SNOWBALL := 1.1              # the snowball fleet: each scale cleared, the growth held x1.1
# TODO 480 (design section 6): the hand's two bonuses for the target the player picked.
const HAND := {"big": 2.5, "cash": 1, "cash_max": 4, "crack_reach": 90.0, "crack_time": 4.0, "crack_mult": 1.25, "crack_max": 8, "cool": 5.0}

# TODO 480 (design/远征长线内容.md v3.1, batch 0): the shared tables.
# Fire rate past the floor becomes logical shots (RunCombat.fire_volley): one volley is at most
# LOGICAL_CAP shots each worked through the chips; the rest is folded into one shot of the average.
const FIRE_FLOOR := 0.12          # the least gap between two volleys of a gun
const LOGICAL_CAP := 24           # logical shots one volley works out one by one
const VISIBLE_SHOTS := 3          # ... of which this many are drawn (the rest only settle)
const EVENT_BATCH_CAP := 4        # echo replays one volley can make (the rest fold into the last)
const PERM_CAP := 1000.0          # the permanent growth multipliers' product, at most (a guard, not a balance)
const DMG_CAP := 1.0e15           # one hit's number, at most
const PERM_MULT := ["breeder", "compound", "teardown"]   # the permanent growth multipliers PERM_CAP guards (not streak: a leak clears it)
# The chips that grow (the snowball fleet's +10% a scale, the lock that asks for three of them): how each is bumped.
const GROWTH := {"scrap": "add", "bounty": "add", "devour": "add", "convert": "add",
	"breeder": "mult", "compound": "mult", "teardown": "mult", "streak": "mult", "profit": "rate"}
const SWAP_CAP := 1.5             # the fire rate the swap chip can make of the added shot, at most (+150%)
# The first fleets (design 3.1): what a run starts with. start_money -1: the run's own START_MONEY.
const FLEETS_ZH := {
	"standard": {"name": "标准舰队", "weapon_slots": 3, "module_slots": 5, "body_slots": 2, "lone_slots": 3, "start_modules": [], "start_money": -1,
		"free_refresh": 0, "pack_half": false, "upgrade_mult": 1.0, "start_body": "", "city_support": false, "early_hp": 1.0, "early_fights": 0, "growth_weight": 1.0, "orders_banned": []},
	"slim": {"name": "精简舰队", "weapon_slots": 1, "module_slots": 7, "body_slots": 2, "lone_slots": 3, "start_modules": ["lone"], "start_money": -1,
		"free_refresh": 0, "pack_half": false, "upgrade_mult": 1.0, "start_body": "", "city_support": false, "early_hp": 1.0, "early_fights": 0, "growth_weight": 1.0, "orders_banned": ["slot_gun"]},
	"market": {"name": "黑市舰队", "weapon_slots": 3, "module_slots": 5, "body_slots": 2, "lone_slots": 3, "start_modules": [], "start_money": 0,
		"free_refresh": 2, "pack_half": true, "upgrade_mult": 1.0, "start_body": "", "city_support": false, "early_hp": 1.0, "early_fights": 0, "growth_weight": 1.0, "orders_banned": []},
	"celestial": {"name": "天体舰队", "weapon_slots": 3, "module_slots": 5, "body_slots": 2, "lone_slots": 3, "start_modules": [], "start_money": -1,
		"free_refresh": 0, "pack_half": false, "upgrade_mult": 2.0, "start_body": "random1", "city_support": true, "early_hp": 1.0, "early_fights": 0, "growth_weight": 1.0, "orders_banned": []},
	"snowball": {"name": "滚雪球舰队", "weapon_slots": 3, "module_slots": 5, "body_slots": 2, "lone_slots": 3, "start_modules": ["scrap"], "start_money": -1,
		"free_refresh": 0, "pack_half": false, "upgrade_mult": 1.0, "start_body": "", "city_support": false, "early_hp": 1.3, "early_fights": 3, "growth_weight": 2.0, "orders_banned": [], "scrap_start": 20.0},
}
# What a fleet's card says, and (locked) what opens it ("用 X 做到 Y"; run_profile.gd met).
const FLEET_ORDER := ["standard", "slim", "market", "celestial", "snowball"]
const FLEET_TEXT_ZH := {
	"standard": {"text": "开局拥有 1 门导弹炮和 6 战备点，无额外规则", "cond": ""},
	"slim": {"text": "仅有 1 个炮位，配备 7 个芯片槽，孤炮倍率始终为 ×2.56", "cond": "仅使用 1 门炮击败城市的巨型威胁"},
	"market": {"text": "开局没有战备点，每座补给站可免费刷新 2 次，补充包半价", "cond": "单局累计刷新货架 8 次，并通关一个尺度"},
	"celestial": {"text": "开局获得 1 门随机天体炮，首场战斗即可使用，主炮升级价格翻倍", "cond": "携带天体炮击败地球轨道的巨型威胁"},
	"snowball": {"text": "开局带废料装甲、成长类芯片更常出现，每通关一个尺度成长翻一点，但前 3 场更难", "cond": "单局同时装备 3 块成长类芯片，并通关一个尺度"},
}
const FLEETS_READY := ["standard", "slim", "market", "celestial", "snowball"]
# The planetary guns' kinds (design 2.1): the key is BODY_NAMES' "scale:slot".
const BODY_CAT := {
	"1:0": "rock", "2:0": "rock", "2:1": "rock", "2:2": "rock", "2:3": "rock",
	"3:0": "giant", "3:1": "giant", "3:3": "giant", "3:4": "giant", "4:1": "giant", "4:2": "giant",
	"1:1": "made", "1:2": "made", "4:0": "made", "4:3": "made",
	"2:4": "star", "5:0": "star", "5:1": "star", "5:3": "star", "5:4": "star", "6:0": "star",
	"6:1": "dense", "6:5": "dense", "7:4": "dense", "8:2": "dense",
	"6:3": "galaxy", "7:0": "galaxy", "7:2": "galaxy", "7:5": "galaxy",
	"8:0": "cosmos", "8:3": "cosmos", "8:4": "cosmos", "9:0": "cosmos"}

const SKILL_COOLDOWN := {"dash": 20.0, "salvo": 30.0}
const DASH_TIME := 2.5
const SALVO_TIME := 5.0
const SALVO_SLUMP := 3.0

# The route (TODO 445): each scale's ten places, from the zone chart, lie on a path read across the
# chart — one place, then four forks of two, then one, then the colossus. Each fight won picks one
# of the next two. BLINDS keeps its name: the kinds of fight on the route.
const BLINDS_ZH := {
	"small": {"name": "普通战", "cash": 2, "hp": 1.0, "count": 0},
	"big": {"name": "精英战", "cash": 4, "hp": 1.5, "count": 3},   # (TODO 505: count 3 -> 6; TODO 510: back to 3, the elite fight's threat is its heavies)
	"boss": {"name": "巨型威胁", "cash": 5, "hp": 2.0, "count": 0},
}
const PATH_LAYERS := [1, 2, 2, 2, 2, 1]   # places per step before the colossus (10 in all)
const LAYER_RAMP := .2           # each step along a scale's route: enemies +20% health
const ELITE_FORK := .6           # a fork of two: chance one of them is an elite fight
const PLAIN_TAG := .5            # a plain fight's chance of carrying a bonus (an elite always does)
# TODO 478: the star chart's real branches. Three route shapes (the widths of the six steps, and which
# place of the next step each place leads to: only neighbours, so the lines do not cross), one drawn for
# each scale. 10 places in all, the colossus after the last. next[step][place] = the next step's places.
const ROUTES := [
	{"widths": [1, 2, 3, 2, 1, 1], "next": [[[0, 1]], [[0, 1], [1, 2]], [[0], [0, 1], [1]], [[0], [0]], [[0]], [[]]]},
	{"widths": [1, 3, 2, 2, 1, 1], "next": [[[0, 1, 2]], [[0], [0, 1], [1]], [[0, 1], [1]], [[0], [0]], [[0]], [[]]]},
	{"widths": [1, 2, 2, 3, 1, 1], "next": [[[0, 1]], [[0], [0, 1]], [[0, 1], [1, 2]], [[0], [0], [0]], [[0]], [[]]]},
]
# The routes' characters: a steady one (plain fights, few rewards), a risky one (half elites, all rich),
# the others as the route always was.
const STEADY_TAG := .25
const RISKY_TAG := .75
const MIXED_ELITE := .3
const ROUTE_TRIES := 20
const ANCHOR_TRIES := 200
const SEE_AHEAD := 3             # the steps ahead whose kinds the chart shows
# Where each scale's ten places sit on the zone chart (x, z of zone_map.gd's anchors), to order the
# route across the chart so its lines do not tangle.
const CHART := [
	[Vector2(0.00, 0.00), Vector2(-5.00, 3.20), Vector2(-1.00, -6.00), Vector2(5.50, -4.00), Vector2(-6.00, -3.00), Vector2(7.00, 5.00), Vector2(4.00, 2.50), Vector2(8.00, -1.00), Vector2(-8.00, 6.00), Vector2(1.00, 8.00)],
	[Vector2(1.43, 0.44), Vector2(0.25, 1.30), Vector2(-1.00, 2.58), Vector2(-1.15, 2.16), Vector2(3.24, -3.94), Vector2(-6.60, 0.00), Vector2(8.54, 0.84), Vector2(1.44, 8.46), Vector2(9.60, 1.00), Vector2(5.50, -5.50)],
	[Vector2(0.00, 0.00), Vector2(1.03, 1.61), Vector2(-3.15, 1.49), Vector2(-1.35, -4.19), Vector2(-4.49, -1.68), Vector2(5.62, -1.04), Vector2(5.97, -1.04), Vector2(7.43, 5.08), Vector2(-4.22, -7.50), Vector2(5.97, -7.26)],
	[Vector2(2.46, 1.34), Vector2(2.91, 1.44), Vector2(-2.17, 3.71), Vector2(-2.67, 4.01), Vector2(-5.26, -3.28), Vector2(4.21, -6.33), Vector2(4.51, -6.13), Vector2(3.05, -6.33), Vector2(-3.91, 8.55), Vector2(-6.82, -6.47)],
	[Vector2(2.40, 0.00), Vector2(-3.00, 0.60), Vector2(0.93, -1.61), Vector2(-0.89, -3.31), Vector2(0.00, 4.00), Vector2(0.87, -0.28), Vector2(-4.80, 2.89), Vector2(-2.15, -6.66), Vector2(4.32, 6.73), Vector2(5.74, -4.67)],
	[Vector2(-1.78, -1.49), Vector2(-0.05, -5.87), Vector2(-6.93, 1.97), Vector2(-5.95, 1.51), Vector2(-1.46, 7.32), Vector2(6.81, 3.15), Vector2(1.70, -7.66), Vector2(6.44, -0.51), Vector2(5.41, 7.23), Vector2(-4.12, 8.91)],
	[Vector2(-5.13, 3.83), Vector2(1.42, -7.47), Vector2(1.81, 4.66), Vector2(-3.95, -1.95), Vector2(3.14, 0.64), Vector2(1.20, 0.60), Vector2(0.00, 0.00), Vector2(-1.50, 2.00), Vector2(4.00, 6.80), Vector2(5.60, 6.40)],
	[Vector2(-0.50, -0.30), Vector2(0.60, 0.50), Vector2(0.00, 0.00), Vector2(-2.60, 2.20), Vector2(-3.60, -3.00), Vector2(3.20, -1.60), Vector2(-5.20, 4.40), Vector2(6.40, -3.40), Vector2(-1.00, -8.20), Vector2(8.00, 6.00)],
	[Vector2(5.53, 5.20), Vector2(6.60, -1.26), Vector2(-5.84, 2.39), Vector2(-2.96, -1.57), Vector2(-2.35, 4.43), Vector2(-7.65, -0.59), Vector2(6.18, -0.51), Vector2(5.18, -4.74), Vector2(0.00, 0.00), Vector2(9.90, 0.00)],
	[Vector2(0.00, 0.00), Vector2(4.00, -3.00), Vector2(-2.00, 2.00), Vector2(5.00, 5.00), Vector2(-3.00, -4.00), Vector2(3.00, 4.00), Vector2(-6.00, -1.00), Vector2(7.00, -6.00), Vector2(-7.00, 6.00), Vector2(1.00, 8.00)],
]
const CLEAN_CASH := 1            # a fight won without the core taking a hit
# A fight's bonus for winning it (shown on the chart before choosing).
const TAGS_ZH := {
	"coupon": {"name": "优惠券", "text": "本站第一件商品免费"},
	"cash": {"name": "战备补给", "text": "立即获得 8 战备点"},
	"repair": {"name": "抢修", "text": "核心立即恢复 30 点生命值"},
	"module": {"name": "模块空投", "text": "立即免费获得一个随机模块（模块槽已满时，改为获得 6 战备点）"},
	"upgrade": {"name": "火力校准", "text": "随机一门炮立即提升一级"},
}
const TAG_POOL := ["coupon", "cash", "repair", "module", "upgrade"]
const TRAITS_ZH := {
	"rain": {"name": "陨石雨", "text": "敌人数量多，生命值低"},
	"iron": {"name": "铁陨石", "text": "装甲敌人较多，防御高、移动慢"},
	"mixed": {"name": "混编", "text": "普通"},
}

# Boss rules: one at random each scale, shown on the boss card from the start.
const RULES_ZH := {
	"armor": {"name": "重装甲", "text": "单发伤害低于装甲门槛时，伤害 -75%（门槛随尺度变化）", "counters": "高射速、低单发伤害"},
	"split": {"name": "分裂护盾", "text": "Boss 每损失 15% 生命值便生成 6 个护卫；护卫存活时，Boss 受到的伤害 -70%", "counters": "纯单体构筑"},
	"jam": {"name": "信号干扰", "text": "Boss 存活期间，主动技能冷却时间翻倍", "counters": "技能爆发"},
	"short": {"name": "断路", "text": "每 10 秒随机断开一个模块芯片的电源，持续 3 秒（提前 1 秒闪烁预警）", "counters": "熔断吞噬、继电器、依赖单个核心模块的构筑"},
	"brace": {"name": "迎击护甲", "text": "每 10 秒内，每门炮对 Boss 的前 3 发攻击无效", "counters": "首发"},
	"inert": {"name": "惰性残骸", "text": "Boss 附近的敌人被击毁时，不触发任何“击毁时”效果", "counters": "引力（余波、殉爆）"},
	"phase": {"name": "相位漂移", "text": "Boss 每 8 秒进行一次相位跳动，清除对其叠加的连续命中层数，并移除集火标记", "counters": "集火协议、校准镜"},
	"tax": {"name": "吞金", "text": "战斗中每漏过一个敌人，扣除 2 战备点", "counters": "依赖战备点的构筑"},
}
const RULE_POOL := ["armor", "split", "jam", "short", "brace", "inert", "phase", "tax"]
# TODO 484: the city's colossus (scale 0) never draws these two; the bot's first-boss wall (28% of runs) was
# mostly these, at a build's weakest. Every other scale draws the whole pool.
const CITY_RULES_OFF := ["brace", "split"]

static func rule_pool(scale_i: int) -> Array:
	if scale_i == 0:
		return RULE_POOL.filter(func(r): return not r in CITY_RULES_OFF)
	return RULE_POOL.duplicate()
# TODO 480 (design section 4): the difficulty rungs, each adding to the ones before it.
const RUNGS_ZH := [
	{"name": "难度 0", "text": "无"},
	{"name": "难度 1", "text": "利息上限 -1", "interest": -1},
	{"name": "难度 2", "text": "精英战增加一条敌群词条", "elite_traits": 2},
	{"name": "难度 3", "text": "部分地点出现强化敌群（生命值 +25%，数量 +20%，奖励 +2 战备点）", "elite_plus": true},
	{"name": "难度 4", "text": "Boss 增加一条附加规则，两条规则同时生效", "boss_rules": 2},
]
const PLUS_HP := 1.25        # a strengthened place: its threats' health
const PLUS_COUNT := 1.2      # ... their number
const PLUS_CASH := 2         # ... and what winning it pays more
const MIXED_PLUS := .5       # a mixed way's chance of one strengthened place of its own
const RUNG_META := .1        # a run won at rung N: its points x (1 + 0.1 N)
# Two rules that together leave no answer (design section 4): the second rule is never drawn to make one.
const RULE_CLASH := [["armor", "brace"], ["armor", "tax"], ["brace", "tax"], ["brace", "inert"], ["inert", "split"], ["inert", "tax"]]

static func rules_clash(a: String, b: String) -> bool:
	for pair in RULE_CLASH:
		if (pair[0] == a and pair[1] == b) or (pair[0] == b and pair[1] == a):
			return true
	return false
const SHORT_EVERY := 10.0
const SHORT_TIME := 3.0
const SHORT_WARN := 1.0
const BRACE_EVERY := 10.0
const BRACE_SHOTS := 3
const INERT_REACH := 140.0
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
# TODO 477: what the run's growth points are worth: a base for going out, then each scale held, each fight
# won, and a bonus for the whole expedition (design/肉鸽跑团模式.md section 12).
const META_BASE := 20
const META_PER_SCALE := 6
const META_PER_FIGHT := .8
const META_WIN := 20
# TODO 477: the goods that answer each boss rule (one such card always on the shelf). weapons: the
# classic gun numbers; modules: chip ids; bodies: which planetary guns ("heavy" = beats of 3 or more,
# "area" = what clears a crowd, "fast" = beats of 2 or fewer, "all", or "" for none).
const COUNTERS := {
	"armor": {"weapons": [1, 2, 5, 6], "modules": ["warhead", "scope", "gambler", "focus", "full"], "bodies": "heavy"},
	"split": {"weapons": [4, 3, 5, 6], "modules": ["aftershock", "chain", "fuse", "parallel", "lens"], "bodies": "area"},
	"jam": {"weapons": [], "modules": ["overclock", "full", "lone", "streak", "gambler", "warhead"], "bodies": ""},
	"short": {"weapons": [], "modules": ["relay", "devour", "lone", "warhead"], "bodies": ""},
	"brace": {"weapons": [0, 6], "modules": ["overclock", "salvo", "echo"], "bodies": "fast"},
	"inert": {"weapons": [1, 2, 5], "modules": ["warhead", "scope", "focus", "full", "gambler", "overflow"], "bodies": "all"},
	"phase": {"weapons": [1, 5], "modules": ["warhead", "full", "overclock", "gambler", "lone"], "bodies": ""},
	"tax": {"weapons": [4, 3, 6], "modules": ["aftershock", "chain", "fuse", "streak", "jackpot"], "bodies": "area"},
}
const COUNTER_AREA := ["cluster", "wave", "ring", "vortex", "loom", "infall", "quake", "gravity", "swarm", "meteor", "crystal", "tide", "kessler", "darkmine"]
const SHOP_ITEMS := 3            # cards on offer at each supply stop (+ two crates + one order)

# Supply crates (TODO 446): bought, opened on the spot, one of three taken.
# TODO 474: packs, like the Joker game's: each stop has one or two on its shelf at random (a gun pack,
# a chip pack, a rare pack), thrown again with the shelf's refresh, one lockable; the choice is
# opened by tearing the pack, one taken (or none: the money does not come back).
const PACKS_ZH := {
	"weapon": {"name": "炮包", "price": 5, "n": 3, "weight": 40.0, "text": "三把炮或升级，挑 1 个"},
	"module": {"name": "芯片包", "price": 4, "n": 4, "weight": 40.0, "text": "四块芯片，挑 1 个"},
	"rare": {"name": "稀有包", "price": 8, "n": 3, "weight": 20.0, "text": "3 块稀有芯片，任选 1 块"},
	"legend": {"name": "全押奖励", "price": 0, "n": 3, "weight": 0.0, "text": "最高稀有度芯片，任选 1 块"},   # (TODO 517: only won, never on a shelf)
}
const PACK_TWO := .4            # the chance a stop has two packs on its shelf (otherwise one)
const LOCK_LIMIT := 1           # cards or packs a stop's lock can hold (a perk may raise it later)
# The market's word on a stop, at most one: weights, the price cuts and rises.
const MARKET_ZH := {
	"none": {"weight": 50.0, "text": ""},
	"deal": {"weight": 20.0, "text": "特价 · %s 半价"},
	"surge": {"weight": 15.0, "text": "涨价 · %s +2 点"},
	"gift": {"weight": 15.0, "text": "赠送 · 战备点 +%d"},
}
const MARKET_SURGE := 2
const MARKET_GIFT := 3
# Standing orders (TODO 446): one on offer each scale, kept for the rest of the run.
const ORDERS_ZH := {
	"slot_gun": {"name": "扩建炮位", "price": 9, "text": "炮位 +1"},
	"slot_chip": {"name": "扩容芯片槽", "price": 8, "text": "模块槽 +1"},
	"discount": {"name": "补给折扣", "price": 7, "text": "补给站所有商品价格降低 1 战备点"},
	"reroll": {"name": "常备刷新", "price": 6, "text": "刷新起价降至 1 战备点"},
	"interest": {"name": "高息债券", "price": 7, "text": "利息上限 +2"},
	"armor": {"name": "加固核心", "price": 8, "text": "核心生命值上限 +25，并立即恢复至满值"},
	"slot_body": {"name": "扩建天体炮位", "price": 12, "text": "天体炮槽位 +1"},
}
const ORDER_POOL := ["slot_gun", "slot_chip", "discount", "reroll", "interest", "armor", "slot_body"]
const ORDER_WEIGHT := {"slot_body": .5}   # (TODO 480: half as likely as the gun place; the rest weigh 1)

# Fights.
# TODO 505 (the user: "still too few"): twice the threats, each half as tough (the whole the same): 15 -> 30 a
# fight, 2 -> 4 a step, the elite fight's 3 -> 6, the health 45 -> 22.5; the colossus itself as it was, its guards
# twice as many and half as tough. The spawn pace follows (FIGHT_SECONDS / the number: twice as dense).
const FIGHT_SECONDS := 28.0      # the spawn window; the fight ends with the last threat down
const ENEMY_HP := 22.5           # (TODO 448: the starting gun took a plain one in two shots; TODO 505: halved, one shot now)
const ELITE_EVERY := 5           # the elite fight: every this many threats is a heavy
# The colossus: BOSS_HP x its scale's base x STEP_GROWTH^BOSS_STEP x the boss fight's 2 (TODO 460:
# the city's comes to about 15000, as tuned for TODO 457).
const BOSS_HP := 1600.0
const BOSS_ROUND := [.8, .78, .72, .87, 1.01, 1.16, 1.17, 1.3, 1.37, 1.43]     # (TODO 462 city wall: up again, so guns levelled with no chips run out the 75 s window; the later scales as tuned; TODO 484: Earth orbit 1.0 -> 1.2; TODO 507: all x0.85, the route the wall now too)
# Heavy armour (the boss rule): a shot under this much glances off, by scale — fixed, as it was
# before the colossus got tougher (4200 x the scale's old boss multiplier x 1%).
const ARMOR_FLOOR := [42.0, 134.4, 378.0, 1118.0, 3360.0, 10120.0, 30000.0, 90650.0, 272000.0, 832000.0]
const BOSS_WINDOW := 75.0
# TODO 468: the colossus's own moves, by scale: scale -> the rotation of skill kinds (combat.gd's
# SKILL_NAMES / SKILL_WINDUP / SKILL_ACTIVE must know each one; run_combat.gd fire_boss_skill does them).
# (design/远征Boss招式.md: two moves a scale, the classic's own first, then the new one; the Earth keeps
# its three tidal moves, so it has no entry.)
const BOSS_MOVES := {
	0: ["meteor_rain", "slab_drop"], 2: ["summon", "suppress_pulse"], 3: ["siege_beam", "barrage"],
	4: ["coma_shield", "tail_sweep"], 5: ["corona", "circuit_cut"], 6: ["magnetic_field", "ring_quake"],
	7: ["summon_ii", "mirror_nave"], 8: ["devour", "time_dilation"], 9: ["siege_beam_ii", "echo_collapse"]}
# The moves' numbers: a blow's share of the core by tier (boss_moves.gd TIER_HIT), the projectiles'
# health as a share of the colossus's, their flight (seconds).
const MOVE_HP := {"slab": .10, "slab_hard": .08, "jammer": .04, "missile": .03, "shard": .015, "ring": .015}
const KILL_STEP := 24             # the cash-out pays 1 for every this many threats shot down…
const KILL_CAP := 3               # …up to this much a fight
# TODO 500: pressure (加压, from the beam game): before a fight (the chart) or during it, as many levels as the
# player dares. Each level: the threats' health x1.5 on the one before, their number +20% (linear), the colossus's
# health x1.5 and more guards, its countdown as it was; the fight's own points +50% a level (linear); won at 3-4
# a chip pack, at 5 and over a rare pack, opened at the stop. A pressed fight that would be lost collapses
# instead: its pay gone, the core -20% of its most (never under 1), no rewind; a colossus that wins goes back
# to the stop to be fought again, the pressure off.
const PRESSURE := {"hp": 1.5, "count": .2, "cash": .5, "pack_at": 3, "rare_at": 5, "crash": .2}   # (TODO 500, kept for old notes; TODO 517 replaced it with STAKES)

# TODO 517 (the user: "in the Joker game one slip in an ordinary round can lose it all"): the stake (押注), set on the
# chart before a fight. The threats harder, the win paid more, the loss costing more. 全押 once a scale (its own
# loss ends the run, rewinds or not); it never stays set for the next fight. A loss with no rewind left ends the run
# whatever the stake.
const STAKES_ZH := {
	"none": {"name": "不押注", "hp": 1.0, "count": 0.0, "cash": 1, "win": "", "loss": "rewind"},
	"small": {"name": "小注", "hp": 1.5, "count": .2, "cash": 1.5, "win": "", "loss": "half_cash"},
	"big": {"name": "大注", "hp": 2.25, "count": .4, "cash": 2.0, "win": "rare", "loss": "chip"},
	"all": {"name": "全押", "hp": 3.4, "count": .6, "cash": 2.5, "win": "legend", "loss": "run"},
}
const STAKE_ORDER := ["none", "small", "big", "all"]
const RARE_PER_SCALE := 1      # 大注's rare packs a scale; past it the pack's worth in points (517 b+c: 2 -> 1)
const STAKE_PRIZE_FROM := 3    # the packs (大注's rare, 全押's three) only from this step on and at the colossus; before it a stake wins points only
const RARE_CASH := 8

static func pressure_mult_text(level: int) -> String:
	# The threats' health at a level, as the player reads it: 1.5, 2.25, 3.4, 5.1, 7.6, 11, 17 ... (big ones by num_text).
	var k: float = pow(float(PRESSURE.hp), level)
	if k >= 10.0:
		return num_text(k)
	return ("%.2f" % k).rstrip("0").trim_suffix(".") if k < 3.0 else ("%.1f" % k).trim_suffix(".0")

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

# TODO 468: the bodies a scale offers (slot numbers of combat.gd BODIES), none for the city.
static func body_slots(scale_i: int) -> Array:
	return BODY_PICK[scale_i] if scale_i >= 0 and scale_i < BODY_PICK.size() else []

static func rule_text(id: String, scale_i: int = 0) -> String:
	# A boss rule's words; the heavy armour's threshold is this scale's (ARMOR_FLOOR), not a typed number.
	if id == "armor":
		var floor_v: float = float(ARMOR_FLOOR[clampi(scale_i, 0, ARMOR_FLOOR.size() - 1)])
		return t("单发伤害低于装甲阈值时，伤害降低 75%%（%s 的阈值：%s）") % [str(SCALE_NAMES[clampi(scale_i, 0, SCALE_NAMES.size() - 1)]), num_text(floor_v)]
	return str(RULES[id].text)

static var force_zh: int = -1   # tests: 1 reads as Chinese, 0 as the others, -1 by the game's language

static func is_zh() -> bool:
	if force_zh >= 0:
		return force_zh == 1
	return TranslationServer.get_locale().begins_with("zh")

# --- the player's language (TODO 525) ---
# The Chinese text is the key: t() reads it in the game's language from locales/game.<code>.translation
# (French, German, Spanish, Portuguese, Russian and Arabic carry the English for the expedition for now).

static func t(text: String) -> String:
	return TranslationServer.translate(text) if text != "" else text

static func pair(p: Array) -> String:
	# A classic ["中文", "English"] pair, read as main.gd's words() reads it: Chinese and English as written,
	# the other languages from the catalogue (English where it has none).
	var locale: String = TranslationServer.get_locale()
	if locale == "zh":
		return str(p[0])
	if locale == "en" or p.size() < 2:
		return str(p[1]) if p.size() > 1 else str(p[0])
	var catalogue: Translation = TranslationServer.get_translation_object(locale)
	return TranslationServer.translate(str(p[0])) if catalogue != null and catalogue.get_message(str(p[0])) != "" else str(p[1])

static func localized(value: Variant) -> Variant:
	# A copy of a table with every Chinese string in it read in the game's language (keys stay as they are).
	if value is String:
		return t(value) if _cjk_pattern().search(value) != null else value
	if value is Dictionary:
		var out: Dictionary = {}
		for k in value:
			out[k] = localized(value[k])
		return out
	if value is Array:
		var list: Array = []
		for v in value:
			list.append(localized(v))
		return list
	return value

static var _cjk: RegEx = null   # (made on first use: the tables at the top are translated before this line runs)

static func _cjk_pattern() -> RegEx:
	if _cjk != null:
		return _cjk
	var r := RegEx.new()
	_cjk = r
	r.compile("[\\x{4e00}-\\x{9fff}\\x{3000}-\\x{303f}\\x{ff00}-\\x{ffef}]")
	return r

static func relocalize() -> void:
	# Every expedition table in the language now set: called when the game sets its language.
	WEAPONS = localized(WEAPONS_ZH)
	MODULES = localized(MODULES_ZH)
	BODY_NAMES = localized(BODY_NAMES_ZH)
	BODY_TEXT = localized(BODY_TEXT_ZH)
	RULES = localized(RULES_ZH)
	SCALE_NAMES = localized(SCALE_NAMES_ZH)
	TAGS = localized(TAGS_ZH)
	PACKS = localized(PACKS_ZH)
	ORDERS = localized(ORDERS_ZH)
	RUNGS = localized(RUNGS_ZH)
	FLEET_TEXT = localized(FLEET_TEXT_ZH)
	LINEAGE = localized(LINEAGE_ZH)
	BODY_CAT_NAMES = localized(BODY_CAT_NAMES_ZH)
	TRAITS = localized(TRAITS_ZH)
	FLEETS = localized(FLEETS_ZH)
	STAKES = localized(STAKES_ZH)
	BLINDS = localized(BLINDS_ZH)
	MARKET = localized(MARKET_ZH)
	for path in ["res://scripts/run/run_card.gd", "res://scripts/run/run_main.gd", "res://scripts/run/run_profile.gd",
			"res://scripts/feedback/feedback_hub.gd", "res://scripts/feedback/feedback_panel.gd"]:
		load(path).relocalize()

static func num_text(v: float, zh_override: int = -1) -> String:
	# A big number in few characters (TODO 478): in Chinese 42, 3360, 10.1 万, 1.2 亿, 3.4 兆 (1 兆 = 1 万亿); in
	# the other languages the classic's K, M, B, T. One function for every number the player reads in the
	# expedition: cards, formulas, hit numbers, results.
	var zh: bool = (zh_override == 1) if zh_override >= 0 else is_zh()
	if not zh:
		return preload("res://scripts/catalog.gd").number(v)
	if v < 10000.0:
		return str(int(roundf(v)))
	if v < 1.0e8:
		return ("%.1f" % (v / 1.0e4)).trim_suffix(".0") + t(" 万")
	if v < 1.0e12:
		return ("%.1f" % (v / 1.0e8)).trim_suffix(".0") + t(" 亿")
	if v < 1.0e16:
		return ("%.1f" % (v / 1.0e12)).trim_suffix(".0") + t(" 兆")
	var exponent: int = int(floor(log(v) / log(10.0)))
	return "%.1f×10^%d" % [v / pow(10.0, exponent), exponent]
