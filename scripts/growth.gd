extends RefCounted

const Protocol = preload("res://scripts/protocol.gd")

# TODO 381 ladder: the small numeric chips folded into their trunk (Protocol.FOLDED) switch on by
# trunk level, free, instead of being bought one by one. Same totals as owning them all.
static func fold_mult(ctx: RefCounted, key: String) -> float:
	var total: float = 1.0
	for e in Protocol.FOLDED:
		if int(ctx.levels.get(str(e.trunk), 0)) >= int(e.at):
			if e.fx.has(key):
				total *= 1.0 + float(e.fx[key])
			if key == "dmg":
				total *= 1.0 + Protocol.RESONANCE  # a folded chip used to count as a card held
	return total

static func fold_sum(ctx: RefCounted, key: String) -> float:
	var total: float = 0.0
	for e in Protocol.FOLDED:
		if int(ctx.levels.get(str(e.trunk), 0)) >= int(e.at) and e.fx.has(key):
			total += float(e.fx[key])
	return total

static func damage_multiplier(ctx: RefCounted) -> float:
	var l: int = int(ctx.levels.damage)
	var bonuses: int = 0
	for threshold in [10, 25, 50, 75, 100, 125, 150]:
		if l >= threshold:
			bonuses += 1
	return pow(1.15, l) * pow(2.0, bonuses) * ctx.proto.mult("dmg") * fold_mult(ctx, "dmg") * Civ.fire_mult(ctx)


static func launcher_count(ctx: RefCounted) -> int:
	return int(pow(2.0, mini(int(ctx.levels.reload) / 10, 14)))


# Volleys never come faster than this, so rounds read as distinct bursts
# instead of merging into a solid line; beams become discrete lances.
const VOLLEY_GAP: float = 0.2
const BEAM_GAP: float = 0.6


static func theoretical_interval(ctx: RefCounted, index: int) -> float:
	return float(ctx.catalog.weapons[index].interval) / pow(1.1, int(ctx.levels.reload)) / ctx.proto.mult("rate") / fold_mult(ctx, "rate")


static func volley_gap(ctx: RefCounted, index: int) -> float:
	return BEAM_GAP if bool(ctx.catalog.weapons[index].beam) else VOLLEY_GAP


static func shot_interval(ctx: RefCounted, index: int) -> float:
	return maxf(volley_gap(ctx, index), theoretical_interval(ctx, index))


static func salvo_packets(ctx: RefCounted, index: int) -> float:
	# Pack the faster launches into each volley without losing the promised +10% cadence.
	return maxf(1.0, volley_gap(ctx, index) / theoretical_interval(ctx, index))


static func shot_damage(ctx: RefCounted, index: int) -> float:
	var targeting: float = 1.0 + int(ctx.levels.targets) * 0.25
	return 50.0 * ctx.damage_multiplier() * float(ctx.catalog.weapons[index].damage_multiplier) * ctx.launcher_count() * targeting * ctx.salvo_packets(index)


static func coverage(ctx: RefCounted, index: int) -> int:
	if ctx.stage==0:return maxi(1, roundi(ctx.launcher_count() * ctx.proto.mult("cover") * fold_mult(ctx, "cover")))  # city: targets per volley
	# Spatial overlap prevents thousands of colocated rounds from counting the
	# same blast footprint repeatedly. Raw single-target damage stays additive.
	# Coverage rate is tuned against the old 1/30 s packing; scale each volley by
	# how many of those old packets it now carries so the rate is unchanged.
	var theoretical: float = theoretical_interval(ctx, index)
	var old_interval: float = maxf(1.0 / 30.0, theoretical)
	var old_packets: float = maxf(1.0, (1.0 / 30.0) / theoretical)
	var value: float = float(ctx.catalog.weapons[index].coverage) * sqrt(ctx.launcher_count()) * sqrt(old_packets) * ctx.shot_interval(index) / old_interval
	value *= 1.0+float(int(ctx.levels.damage)/25)*.1
	if ctx.stage >= 2:
		value *= 1.0 + int(ctx.levels.area) * 0.18
		value *= 1.3 if int(ctx.levels.area)>=10 else 1.0
		value *= 1.25 if int(ctx.levels.area)>=25 else 1.0
	value *= 1.0 + int(ctx.levels.pierce) * 0.25 + int(ctx.levels.targets) * 0.3
	# Coverage is the secondary stat; damage vs. rising HP is the main wall.
	value *= 12.0 * ctx.proto.mult("cover") * fold_mult(ctx, "cover")
	return maxi(1, int(value))


static func crit_chance(ctx: RefCounted) -> float:
	return int(ctx.levels.crit) * 0.02 + ctx.proto.fx("crit")


static func crit_multiplier(ctx: RefCounted) -> float:
	# Each percentage point above guaranteed crit adds three points of crit damage.
	return 2.0 + int(ctx.levels.crit) / 25 + maxf(0.0, crit_chance(ctx) - 1.0) * 3.0 + ctx.proto.fx("critx")


static func nominal_dps(ctx: RefCounted) -> float:
	var total: float = 0.0
	for i in range(ctx.STAGE_COUNT):
		if ctx.owned[i]:
			total += ctx.shot_damage(i) / ctx.shot_interval(i)
	# Turrets together add 5% of the arsenal per turret bought.
	total *= 1.0 + (0.05 + ctx.proto.fx("turret") + fold_sum(ctx, "turret")) * int(ctx.levels.get("turrets", 0)) + ctx.BODY_SHARE * ctx.proto.mult("body") * ctx.total_bodies()
	return total * (1.0 + minf(1.0, ctx.crit_chance()) * (ctx.crit_multiplier() - 1.0))


# Core upgrades are compared with each other: running one far ahead of the rest costs more,
# so the shop rewards a rounded defense (and the build's own stats) over pure warhead stacking.
const CORE_UPGRADES: Array[String] = ["damage", "reload", "crit", "area", "pierce", "targets"]
const STACK_FREE: int = 20
const STACK_TAX: float = 1.035
static var stack_on: bool = true  # V3.0.1: the comparison build without the tax (tests: SG_NOSTACK=1)

static func stack_excess(ctx: RefCounted, index: int) -> int:
	var u: Resource = ctx.catalog.upgrades[index]
	if not str(u.key) in CORE_UPGRADES or not stack_on:
		return 0
	var total: float = 0.0
	var count: int = 0
	for other in ctx.catalog.upgrades:
		if other == u or not str(other.key) in CORE_UPGRADES or ctx.stage < int(other.unlock_stage) or bool(other.retired):
			continue
		total += int(ctx.levels[other.key])
		count += 1
	if count == 0:
		return 0
	return maxi(0, int(ctx.levels[u.key]) - int(total / count) - (STACK_FREE * 2 if Civ.boosted(ctx, str(u.key)) else STACK_FREE))

static func upgrade_cost(ctx: RefCounted, index: int, count: int = 1) -> float:
	var u: Resource = ctx.catalog.upgrades[index]
	var level: int = int(ctx.levels[u.key])
	var g: float = float(u.cost_growth)
	return float(u.base_cost) * pow(g, level) * (pow(g, count) - 1.0) / (g - 1.0) * ctx.proto.mult("cost") * pow(STACK_TAX, stack_excess(ctx, index)) * (.8 if Civ.boosted(ctx, str(u.key)) else 1.0)


# Each purchase raises a trunk this many levels at once, for the price of them all (TODO 348):
# half as many purchases, each one twice the size, and the same power for the same money.
const LEVEL_STEP := 2

static func step_cost(ctx: RefCounted, index: int, purchases: int = 1) -> float:
	return upgrade_cost(ctx, index, purchases * LEVEL_STEP)

static func buy_upgrade(ctx: RefCounted, index: int, requested: int = 1) -> int:
	if index < 0 or index >= ctx.catalog.upgrades.size():
		return 0
	var u: Resource = ctx.catalog.upgrades[index]
	if ctx.stage < int(u.unlock_stage) or bool(u.retired):
		return 0
	var bought: int = 0
	var overdrive_before: int = ctx.overdrive_rounds(ctx.stage) if u.key == "reload" else 0
	for i in range(mini(requested, 1000)):
		var price: float = ctx.upgrade_cost(index, LEVEL_STEP)
		if ctx.money + 0.00001 < price:
			break
		ctx.money = maxf(0.0, ctx.money - price)
		ctx.levels[u.key] = int(ctx.levels[u.key]) + LEVEL_STEP
		bought += LEVEL_STEP
	if bought > 0:
		if u.key == "reload" and int(ctx.levels.reload) / 10 > (int(ctx.levels.reload) - bought) / 10:
			ctx.notice.emit(TranslationServer.translate("发射器进化 · 齐射数量 ×2"))
		elif u.key == "reload" and ctx.overdrive_rounds(ctx.stage) > overdrive_before:
			ctx.notice.emit(TranslationServer.translate("射速超频 · 每轮齐射追加 %d 发重型弹头") % ctx.overdrive_rounds(ctx.stage))
		elif u.key == "damage":
			for threshold in [150,125,100,75,50,25,10]:
				if int(ctx.levels.damage)>=threshold and int(ctx.levels.damage)-bought<threshold:
					ctx.notice.emit(TranslationServer.translate("弹头突破 · 达到 Lv.%d，全体系伤害 ×2")%threshold)
					break
		ctx.checkpoint.emit()
	return bought


static func automation_available(ctx: RefCounted) -> bool:
	return not ctx.automation and (ctx.stage > 0 or ctx.wave >= (3 if ctx.proto.fx("early_auto") > 0.0 else 6))


static func buy_automation(ctx: RefCounted) -> bool:
	if not ctx.automation_available() or ctx.money < 200.0:
		return false
	ctx.money -= 200.0
	ctx.automation = true
	ctx.manual_held = false
	ctx.manual_queued = false
	ctx.notice.emit(TranslationServer.translate("自动防御系统已启动 · 点击敌方目标可指定集火"))
	ctx.checkpoint.emit()
	return true


static func buy_weapon(ctx: RefCounted) -> bool:
	var price: float = float(ctx.stage_data().weapon_price)
	if ctx.owned[ctx.stage] or ctx.money < price:
		return false
	ctx.money -= price
	ctx.owned[ctx.stage] = true
	ctx.cooldowns[ctx.stage] = 0.0
	ctx.notice.emit(TranslationServer.translate(ctx.catalog.weapons[ctx.stage].title) + TranslationServer.translate("系统已上线 · 全局升级效果已继承"))
	ctx.checkpoint.emit()
	return true
