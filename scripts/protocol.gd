extends RefCounted
# Last Light Protocol: the run's cards (drafted three at a time), the permanent star
# chart bought with afterglow, and the doom level the run was started on.
# Every effect is a named number; the sim asks fx("dmg") and folds it into its formulas.
#   card fx stack per copy; star nodes and doom levels add once.
# Text pairs are [Chinese, English]; tools/extract_strings.py collects them for translation.

const RARITY_WEIGHT: Array[float] = [70.0, 25.0, 5.0]
const RARITY_NAME: Array = [["普通", "COMMON"], ["稀有", "RARE"], ["传奇", "LEGENDARY"]]

# Keys that multiply (value adds to a ×1 base per copy, stacking multiplicatively).
const MULTIPLY: Array[String] = ["dmg", "rate", "cash", "bossdmg", "ult", "body", "cover", "afterglow"]

const CARDS: Dictionary = {
	"high_explosive": {"r": 0, "n": ["高爆装药", "High Explosive"], "d": ["伤害 +20%", "Damage +20%"], "fx": {"dmg": 0.2}},
	"quick_load": {"r": 0, "n": ["快速装填", "Quick Load"], "d": ["射速 +15%", "Fire rate +15%"], "fx": {"rate": 0.15}},
	"calibration": {"r": 0, "n": ["瞄准校正", "Sight Calibration"], "d": ["暴击率 +8%", "Critical chance +8%"], "fx": {"crit": 0.08}},
	"war_bonds": {"r": 0, "n": ["战争债券", "War Bonds"], "d": ["资金收益 +20%", "Funds earned +20%"], "fx": {"cash": 0.2}},
	"bulk_order": {"r": 0, "n": ["批量采购", "Bulk Order"], "d": ["升级价格 -12%", "Upgrade prices -12%"], "fx": {"cost": -0.12}},
	"armor_piercer": {"r": 0, "n": ["破甲弹", "Armor Piercer"], "d": ["对巨型威胁伤害 +30%", "Damage to colossal threats +30%"], "fx": {"bossdmg": 0.3}},
	"charge_cell": {"r": 0, "n": ["聚能电池", "Charge Cell"], "d": ["大招充能速度 +25%", "Ultimate charges 25% faster"], "fx": {"ult": 0.25}},
	"reinforced": {"r": 0, "n": ["加固", "Reinforced"], "d": ["防线所受伤害 -25%", "Defense takes 25% less damage"], "fx": {"breach": -0.25}},
	"turret_mesh": {"r": 0, "n": ["炮塔网络", "Turret Mesh"], "d": ["每座炮塔额外 +2% 全体系火力", "Each turret adds another 2% to total firepower"], "fx": {"turret": 0.02}},
	"resonance": {"r": 0, "n": ["天体共振", "Body Resonance"], "d": ["改造天体的火力 +40%", "Converted bodies fire 40% harder"], "fx": {"body": 0.4}},
	"wide_fuse": {"r": 0, "n": ["广域引信", "Wide Fuse"], "d": ["范围覆盖 +25%", "Coverage +25%"], "fx": {"cover": 0.25}},
	"interest": {"r": 0, "n": ["复利", "Compound Interest"], "d": ["每波开始时获得当前资金 4% 的利息（不超过本波收益的 2 倍）", "Each wave pays 4% interest on your funds (at most twice the wave's income)"], "fx": {"interest": 0.04}},
	"chain_reaction": {"r": 1, "n": ["连爆", "Chain Reaction"], "d": ["击毁敌人时 25% 概率引爆，波及附近敌人", "Kills have a 25% chance to detonate and hit nearby threats"], "fx": {"burst": 0.25}},
	"arc": {"r": 1, "n": ["电弧", "Arc"], "d": ["暴击时 30% 概率跳向最近的另一个目标（50% 伤害）", "Critical hits have a 30% chance to arc to the next target (50% damage)"], "fx": {"chain": 0.3}},
	"execution": {"r": 1, "n": ["处决协议", "Execution"], "d": ["巨型威胁生命低于 20% 时，受到的伤害 ×2", "Colossal threats below 20% take double damage"], "fx": {"execute": 1.0}},
	"bounty": {"r": 1, "n": ["猎头", "Bounty"], "d": ["精英敌人的资金 ×3", "Elites pay three times as much"], "fx": {"elite": 2.0}},
	"opening_salvo": {"r": 1, "n": ["先手", "Opening Salvo"], "d": ["巨型威胁出现时，大招立刻充能 50%", "When a colossal threat appears, your ultimate gains 50% charge"], "fx": {"ultboss": 0.5}},
	"glass_cannon": {"r": 1, "n": ["玻璃大炮", "Glass Cannon"], "d": ["伤害 +50%，防线所受伤害 +50%", "Damage +50%, defense takes 50% more damage"], "fx": {"dmg": 0.5, "breach": 0.5}},
	"overclock": {"r": 1, "n": ["超频", "Overclock"], "d": ["射速 +35%，升级价格 +15%", "Fire rate +35%, upgrade prices +15%"], "fx": {"rate": 0.35, "cost": 0.15}},
	"killing_edge": {"r": 1, "n": ["致命锋芒", "Killing Edge"], "d": ["暴击伤害 +100%", "Critical damage +100%"], "fx": {"critx": 1.0}},
	"time_dilation": {"r": 1, "n": ["时间膨胀", "Time Dilation"], "d": ["巨型威胁的撞击倒计时 +25%", "Colossal threats take 25% longer to impact"], "fx": {"bosstime": 0.25}},
	"windfall": {"r": 1, "n": ["意外之财", "Windfall"], "d": ["立即获得相当于本波全部收益 1.5 倍的资金", "Gain 1.5 times this wave's full income right now"], "fx": {"windfall": 1.5}},
	"matrix": {"r": 2, "lock": "p_legend", "n": ["协议矩阵", "Protocol Matrix"], "d": ["每持有一张协议卡，伤害 +6%", "Damage +6% for every protocol card you hold"], "fx": {"per_card": 0.06}},
	"supernova": {"r": 2, "lock": "p_legend", "n": ["超新星", "Supernova"], "d": ["击毁敌人必定引爆，波及伤害翻倍", "Every kill detonates, and the blast hits twice as hard"], "fx": {"burst": 1.0, "burstdmg": 1.0}},
	"singularity": {"r": 2, "lock": "p_legend", "n": ["奇点", "Singularity"], "d": ["大招结束后返还 40% 充能", "Each ultimate refunds 40% of its charge"], "fx": {"ultrefund": 0.4}},
	"last_light": {"r": 2, "lock": "p_legend", "n": ["最后的光", "Last Light"], "d": ["每章一次：防线将被突破时恢复到 50%", "Once per chapter, a breach is stopped and the defense recovers to 50%"], "fx": {"phoenix": 1.0}},
	"golden_age": {"r": 2, "lock": "p_legend", "n": ["黄金时代", "Golden Age"], "d": ["资金收益 ×2，升级价格 +30%", "Funds earned ×2, upgrade prices +30%"], "fx": {"cash": 1.0, "cost": 0.3}},
	"lens": {"r": 2, "lock": "p_legend", "n": ["引力透镜", "Gravitational Lens"], "d": ["暴击率 +20%，暴击伤害 +100%", "Critical chance +20%, critical damage +100%"], "fx": {"crit": 0.2, "critx": 1.0}},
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
	{"n": ["第 5 波不再抽取协议", "No protocol draft at wave 5"], "fx": {"no_mid_draft": 1}},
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
# Star chart owned for this run (copied from the meta file when the run starts).
var nodes: Array[String] = ["core"]
var cache: Dictionary = {}

func reset(owned_nodes: Array, doom_level: int) -> void:
	held.clear()
	offer.clear()
	nodes.assign(owned_nodes)
	if not "core" in nodes:
		nodes.append("core")
	doom = clampi(doom_level, 0, MAX_DOOM)
	phoenix_used = false
	drafted.clear()
	rerolls_left = int(fx("rerolls"))
	cache.clear()

func rebuild() -> void:
	# Fold every source into one table so the hot formulas only do a lookup.
	cache.clear()
	for id in held:
		if CARDS.has(id):
			add(CARDS[id].fx)
	for id in nodes:
		if NODES.has(id):
			add(NODES[id].fx)
	for i in range(mini(doom, DOOM.size())):
		add(DOOM[i].fx)
	var per_card: float = float(cache.get("per_card", 0.0))
	if per_card > 0.0:
		cache["dmg_x"] = float(cache.get("dmg_x", 1.0)) * (1.0 + per_card * held.size())

func add(effects: Dictionary) -> void:
	for key in effects:
		var value: float = float(effects[key])
		if key in MULTIPLY:
			cache[key + "_x"] = float(cache.get(key + "_x", 1.0)) * (1.0 + value)
		else:
			cache[key] = float(cache.get(key, 0.0)) + value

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

func pool() -> Array[String]:
	var ids: Array[String] = []
	for id in CARDS:
		var lock: String = str(CARDS[id].get("lock", ""))
		if lock == "" or lock in nodes:
			ids.append(id)
	return ids

func draw(rng: RandomNumberGenerator) -> Array[String]:
	var choices: int = 3 + int(fx("choices"))
	var weights: Array[float] = RARITY_WEIGHT.duplicate()
	var rare: float = fx("rare")
	weights[1] *= 1.0 + rare
	weights[2] *= 1.0 + rare * 2.0
	var candidates: Array[String] = pool()
	offer.clear()
	while offer.size() < choices and not candidates.is_empty():
		var total: float = 0.0
		for id in candidates:
			total += weights[int(CARDS[id].r)]
		var roll: float = rng.randf() * total
		var pick: String = candidates[0]
		for id in candidates:
			roll -= weights[int(CARDS[id].r)]
			if roll <= 0.0:
				pick = id
				break
		offer.append(pick)
		candidates.erase(pick)
	return offer

func take(id: String) -> bool:
	if not id in offer:
		return false
	held.append(id)
	offer.clear()
	cache.clear()
	return true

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
	return {"held": held.duplicate(), "offer": offer.duplicate(), "doom": doom, "rerolls_left": rerolls_left, "phoenix_used": phoenix_used, "drafted": drafted.duplicate(), "nodes": nodes.duplicate()}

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
	cache.clear()

static func text(pair: Array, language: String) -> String:
	# Like main.words(): Chinese and English as written, other languages via the catalogue.
	if language == "zh":
		return str(pair[0])
	if language == "en":
		return str(pair[1])
	var catalogue: Translation = TranslationServer.get_translation_object(TranslationServer.get_locale())
	return TranslationServer.translate(str(pair[0])) if catalogue != null and catalogue.get_message(str(pair[0])) != "" else str(pair[1])
