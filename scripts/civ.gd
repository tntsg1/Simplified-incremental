extends RefCounted
class_name Civ
# Scale-jump refactor (TODO 399, design/尺度跃迁重构.md), step 1: the two new resources.
#   Research: earned from waves, elites, the wave-4 pack, the vanguard and the colossus; buys the
#   big upgrades (and, later, protocol nodes and body specialisations).
#   Energy: every chapter cleared becomes a node of the civilization network that yields energy
#   while the fight runs; energy is not spent but split three ways (firepower / research /
#   autonomy). Before chapter 4 it all goes to firepower.
# Everything lives on the sim (Combat): research, nodes {"stage": level}, energy_split [f, r, a].

const R_WAVE := .75       # research per held wave after the city
const R_CITY_WAVE := 1.25 # the city has no elites or peak threats to fund its two big upgrades
const R_ELITE := .03       # 6.3: elites come by the hundred a chapter; .25 made research a flood
const R_PACK := .5        # each threat of the wave-4 pack
const R_VANGUARD := 4.0
const R_BOSS := 8.0
const R_PER_ENERGY := .006 # research a second per doubling of the energy sent to research (6.3: log, like firepower)
const FIRE_K := .25       # firepower: x(1 + FIRE_K * log2(1 + energy sent to it))
const NODE_GROW := 1.25   # a node's yield per level
const NODE_COST := .3     # expanding a node, in waves of income at the current wave ...
const NODE_COST_GROW := 1.45 # ... growing this much per level (6.1: yield ×1.25 a level, milestones double it)
const SPLIT_OPEN := 3     # the split opens in chapter 4 (stage index 3)
# Research a replayed chapter starts with (what the campaign route has by then, roughly).
const START_RESEARCH := [0.0, 9.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0, 40.0]

static func node_level(ctx, s: int) -> int:
	return int(ctx.nodes.get(str(s), 0))

static func node_yield(s: int, level: int) -> float:
	# Later chapters' nodes yield more: a chapter's scale is what its node carries forward.
	if level <= 0:
		return 0.0
	var boost: float = 1.0
	for m in MILESTONES:
		if level >= int(m):
			boost *= 2.0
	return float(s + 1) * pow(NODE_GROW, level - 1) * boost

static func node_support(ctx, s: int) -> float:
	# The next cleared civilization supports the previous one. This is derived from existing
	# node levels, so old saves gain the connection without changing or resetting their progress.
	var next_level: int = node_level(ctx, s + 1)
	if node_level(ctx, s) <= 0 or next_level <= 0:
		return 1.0
	return 1.0 + .1 * log(1.0 + float(next_level)) / log(2.0)

static func effective_node_yield(ctx, s: int) -> float:
	return node_yield(s, node_level(ctx, s)) * node_support(ctx, s)

static func energy(ctx) -> float:
	var e: float = 0.0
	for key in ctx.nodes:
		e += effective_node_yield(ctx, int(key))
	return e

static func split(ctx) -> Array:
	# Fire / research / autonomy shares; all to firepower until the split opens.
	if int(ctx.stage) < SPLIT_OPEN:
		return [1.0, 0.0, 0.0]
	var s: Array = ctx.energy_split
	var total: float = maxf(0.0001, float(s[0]) + float(s[1]) + float(s[2]))
	return [float(s[0]) / total, float(s[1]) / total, float(s[2]) / total]

static func fire_mult(ctx) -> float:
	if ctx.nodes.is_empty() or ctx.siege:
		return 1.0
	return (1.0 + FIRE_K * log(1.0 + energy(ctx) * float(split(ctx)[0]) * (1.25 if has_ability(ctx, 3) else 1.0)) / log(2.0)) * (1.0 + SPLIT_GAIN[0] * split_tier(ctx, 0))

static func research_rate(ctx) -> float:
	# 6.3: logarithmic like firepower — a network ten times bigger is not ten times the research.
	var sent: float = energy(ctx) * float(split(ctx)[1])
	return log(1.0 + sent) / log(2.0) * R_PER_ENERGY * research_boost(ctx) * (1.0 + SPLIT_GAIN[1] * split_tier(ctx, 1)) if sent > 0.0 else 0.0

static func autonomy(ctx) -> float:
	return energy(ctx) * float(split(ctx)[2])

static func tick(ctx, delta: float) -> void:
	if ctx.mode in ["wave", "boss"] and not ctx.paused:
		ctx.research += research_rate(ctx) * delta
	ctx.auto_body_rate = autonomy_body_rate(ctx)  # once a frame: the bodies read it on every shot

static func earn(ctx, amount: float) -> void:
	if amount > 0.0 and not ctx.siege:
		amount *= research_boost(ctx)
		ctx.research += amount
		ctx.research_gained.emit(amount)

static func on_kill(ctx, e: Dictionary) -> void:
	# A threat is down: elites and the wave-4 pack pay research (the vanguard pays on its own).
	if bool(e.get("boss", false)) or e.has("vanguard"):
		return
	if e.has("peak"):
		earn(ctx, R_PACK)
	elif bool(e.get("elite", false)):
		earn(ctx, R_ELITE)

static func chapter_cleared(ctx) -> void:
	# The colossus is down: research for it, and the chapter joins the network as a node.
	earn(ctx, R_BOSS)
	if int(ctx.challenge) < 0 and node_level(ctx, int(ctx.stage)) <= 0:
		ctx.nodes[str(ctx.stage)] = 1
	# The draw-in plays on every colossus (a replayed chapter too); only the campaign keeps the node.
	if not ctx.siege:
		ctx.node_added.emit(int(ctx.stage))

static func node_cost(ctx, s: int) -> float:
	# 6.3: anchored on the damage trunk's price as the chapter began (node_base), so levelling the
	# guns within a chapter no longer makes the network dearer.
	return node_anchor(ctx) * NODE_COST * pow(NODE_COST_GROW, node_level(ctx, s))

static func node_anchor(ctx) -> float:
	# 6.3: one wave's income at the current wave (it follows the chapter's economy, not the
	# player's gun levels). node_base keeps the last value for menus between waves.
	if ctx.mode in ["wave", "boss", "intermission"] and int(ctx.wave_total) > 0:
		return ctx.member_reward() * float(ctx.wave_total)
	return ctx.node_base if ctx.node_base > 0.0 else ctx.member_reward() * 40.0

static func anchor_chapter(ctx) -> void:
	ctx.node_base = node_anchor(ctx)

static func expand(ctx, s: int) -> bool:
	if node_level(ctx, s) <= 0:
		return false
	var cost: float = node_cost(ctx, s)
	if ctx.money + 0.00001 < cost:
		return false
	ctx.money -= cost
	ctx.nodes[str(s)] = node_level(ctx, s) + 1
	if node_level(ctx, s) == ABILITY_LEVEL:
		sync(ctx)  # its own ability comes in
	return true

static func challenge_start(ctx, s: int) -> void:
	# A replayed chapter: the chapters before it stand as level-1 nodes, and it starts with the
	# research the campaign would have by then.
	ctx.nodes = {}
	for i in range(s):
		ctx.nodes[str(i)] = 1
	ctx.research = float(START_RESEARCH[clampi(s, 0, START_RESEARCH.size() - 1)])
	ctx.protocol = ""
	ctx.specs = []
	ctx.body_roles = {}
	sync(ctx)

static func save(ctx) -> Dictionary:
	return {"research": ctx.research, "nodes": ctx.nodes.duplicate(), "split": ctx.energy_split.duplicate(), "protocol": ctx.protocol, "specs": ctx.specs.duplicate(), "modules_off": ctx.modules_off.duplicate(), "roles": ctx.body_roles.duplicate(), "split_seen": ctx.split_seen, "spec_spent": ctx.spec_spent, "node_base": ctx.node_base, "zones": ctx.zone_max.duplicate(), "frontier": ctx.frontier, "auto_push": ctx.auto_push, "farm_open": ctx.farm_open, "mastery": ctx.mastery, "mastery_zone": ctx.mastery_zone}

static func load_from(ctx, data: Dictionary) -> void:
	var c: Variant = data.get("civ", {})
	if not c is Dictionary:
		c = {}
	var r: float = float(c.get("research", 0.0))
	ctx.research = r if is_finite(r) and r >= 0.0 else 0.0
	ctx.nodes = {}
	var n: Variant = c.get("nodes", {})
	if n is Dictionary:
		for key in n:
			if str(key).is_valid_int() and int(key) >= 0 and int(key) < 10:
				ctx.nodes[str(int(key))] = clampi(int(n[key]), 0, 999)
	var sp: Variant = c.get("split", [1.0, 0.0, 0.0])
	ctx.energy_split = [1.0, 0.0, 0.0]
	if sp is Array and sp.size() == 3:
		ctx.energy_split = [maxf(0.0, float(sp[0])), maxf(0.0, float(sp[1])), maxf(0.0, float(sp[2]))]
	ctx.protocol = str(c.get("protocol", ""))
	if not PROTOCOLS.has(ctx.protocol):
		ctx.protocol = ""
	ctx.split_seen = bool(c.get("split_seen", false))
	ctx.zone_max = {}
	var zv: Variant = c.get("zones", {})
	if zv is Dictionary:
		for key in zv:
			if str(key).is_valid_int():
				ctx.zone_max[str(int(key))] = clampi(int(zv[key]), 0, 11)
	ctx.auto_push = bool(c.get("auto_push", true))  # TODO 429: the player's switch, kept
	ctx.farm_open = bool(c.get("farm_open", false))
	ctx.mastery = clampi(int(c.get("mastery", 0)), 0, 10)
	ctx.mastery_zone = str(c.get("mastery_zone", ""))
	ctx.frontier = clampi(int(c.get("frontier", -1)), -1, 9)
	if not ctx.zone_max.has(str(ctx.stage)):
		# An older save: the waves before the current one have been held.
		ctx.zone_max[str(ctx.stage)] = maxi(0, int(ctx.wave) - 1)
	var nb: float = float(c.get("node_base", 0.0))
	ctx.node_base = nb if is_finite(nb) and nb > 0.0 else 0.0
	ctx.body_roles = {}
	var ro: Variant = c.get("roles", {})
	if ro is Dictionary:
		for key in ro:
			if ROLES.has(str(ro[key])) and str(key).count(":") == 1:
				ctx.body_roles[str(key)] = str(ro[key])
	ctx.modules_off = []
	var mo: Variant = c.get("modules_off", [])
	if mo is Array:
		for key in mo:
			if MODULES.has(str(key)) and not str(key) in ctx.modules_off:
				ctx.modules_off.append(str(key))
	ctx.specs = []
	var sv: Variant = c.get("specs", [])
	if sv is Array:
		for raw in sv:
			var id: String = str(raw)
			if OLD_SPECS.has(id):
				# Once: the old id is gone after this load, so it cannot refund twice.
				var now: String = str(OLD_SPECS[id])
				ctx.research += float(OLD_COST[id.get_slice("_", 2)]) - spec_price(ctx, now)
				id = now
			if SPECS.has(id) and spec_protocol(id) == ctx.protocol and not id in ctx.specs:
				ctx.spec_spent += spec_price(ctx, id) if not c.has("spec_spent") else 0.0
				ctx.specs.append(id)
	if c.has("spec_spent"):
		var ss: float = float(c.spec_spent)
		ctx.spec_spent = ss if is_finite(ss) and ss >= 0.0 else 0.0
	sync(ctx)


# --- The main protocol (TODO 399 step 3, design §4) ---------------------------------------------
# Chosen at chapter 2's start: volley (Twin Mount), arc (Chain Arc) or blast (Detonation). The
# chosen line's core big upgrade costs PROTOCOL_DISCOUNT less research, and three specialisations
# open, bought with research in order. It can be changed between waves and between chapters; the
# specialisations' research comes back in full.
const PROTOCOL_OPEN := 1          # chapter 2
const PROTOCOL_DISCOUNT := .3
const PROTOCOLS := {
	"volley": {"core": "twin_mount", "n": ["齐射", "Volley"], "d": ["一次打出更多炮弹，专打硬目标", "More rounds at once, built for tough targets"]},
	"arc": {"core": "arc_chain", "n": ["电弧", "Arc"], "d": ["电弧在敌群中跳跃，越密越强", "Arcs leap through the crowd, the denser the better"]},
	"blast": {"core": "detonation", "n": ["爆炸", "Blast"], "d": ["击毁引发连锁爆炸，清场最快", "Kills set off chain explosions, the fastest clear"]},
}
const PROTOCOL_ORDER := ["volley", "arc", "blast"]
# Specialisations (6.2, design v2): each protocol three branches of four stages; stage I is a number,
# II-IV change how it fights. Stages open in chapters 2 / 4 / 6 / 8; a branch is bought in order.
const SPEC_OPEN := [1, 3, 5, 7]          # stage index each stage opens at
const SPEC_COST := [3.0, 6.0, 10.0, 16.0] # research
const SPEC_SAME := 1.5                     # each other branch's same stage already held multiplies the price
const RESEARCH_EXP := .75                  # the research share's diminishing return
const BRANCHES := {
	"volley": [["load", ["装填", "Reload"]], ["pierce", ["穿甲", "Armour-piercing"]], ["focus", ["集火", "Focus"]]],
	"arc": [["conduct", ["传导", "Conduction"]], ["ion", ["电离", "Ionisation"]], ["discharge", ["放电", "Discharge"]]],
	"blast": [["chain", ["殉爆", "Detonation"]], ["burn", ["燃烧", "Burn"]], ["clear", ["清场", "Clearance"]]],
}
const SPECS := {
	"volley_load_1": {"fx": {"rate": .25}, "n": ["快速装填", "Quick Reload"], "d": ["射速 +25%", "Fire rate +25%"]},
	"volley_load_2": {"fx": {"streak": .04}, "n": ["连射", "Rapid Chain"], "d": ["连续命中同一目标，每发伤害 +4%，最多 +40%", "Each hit in a row on one target +4% damage, up to +40%"]},
	"volley_load_3": {"fx": {"body_salvo": 1.0}, "n": ["天体齐射", "Body Salvo"], "d": ["每 8 秒所有天体炮额外齐射一次", "Every 8 s every body fires one extra volley"]},
	"volley_load_4": {"fx": {"odcap": .5}, "n": ["弹幕", "Barrage"], "d": ["射速超频上限 +50%", "Overdrive cap +50%"]},
	"volley_pierce_1": {"fx": {"critx": .6}, "n": ["穿甲弹芯", "AP Core"], "d": ["暴击伤害 +60%", "Critical damage +60%"]},
	"volley_pierce_2": {"fx": {"elitedmg": .4, "bossdmg": .4}, "n": ["重甲克星", "Armour Bane"], "d": ["对精英和巨型威胁伤害 +40%", "+40% damage to elites and colossi"]},
	"volley_pierce_3": {"fx": {"execute": 1.0}, "n": ["终结", "Finisher"], "d": ["巨型威胁低于 20% 生命时伤害 ×2", "Colossi below 20% take double damage"]},
	"volley_pierce_4": {"fx": {"bosscrit": 1.0}, "n": ["弱点洞穿", "Weak Point"], "d": ["对巨型威胁的暴击伤害再 +100%", "Critical hits on colossi deal +100% more"]},
	"volley_focus_1": {"fx": {"dmg": .3}, "n": ["校准", "Calibration"], "d": ["伤害 +30%", "Damage +30%"]},
	"volley_focus_2": {"fx": {"pierceplus": 1.0}, "n": ["贯穿", "Penetrator"], "d": ["炮弹额外穿透 1 个敌人", "Rounds pass through to one more threat"]},
	"volley_focus_3": {"fx": {"twincrit": 1.0}, "n": ["双发必中", "Double Tap"], "d": ["双联装每两发至少有一发暴击", "At least one round in two crits"]},
	"volley_focus_4": {"fx": {"focusdmg": .5}, "n": ["锁定", "Lock-on"], "d": ["你点名的目标受伤 +50%", "Your marked target takes +50%"]},
	"arc_conduct_1": {"fx": {"hops": 2.0}, "n": ["跃迁线圈", "Leap Coils"], "d": ["电弧多跳 2 次", "Arcs leap 2 more times"]},
	"arc_conduct_2": {"fx": {"arcdmg": .8}, "n": ["高压", "High Voltage"], "d": ["电弧伤害 +80%", "Arc damage +80%"]},
	"arc_conduct_3": {"fx": {"arccrit": 1.0}, "n": ["电弧暴击", "Arc Crits"], "d": ["电弧也会暴击", "Arcs can crit"]},
	"arc_conduct_4": {"fx": {"chain": .4}, "n": ["分叉", "Forking"], "d": ["暴击时再分叉概率 +40%", "+40% chance a crit forks another arc"]},
	"arc_ion_1": {"fx": {"shocked": .25}, "n": ["带电标记", "Charge Mark"], "d": ["被电过的敌人 3 秒内受伤 +25%", "Arc-struck threats take +25% for 3 s"]},
	"arc_ion_2": {"fx": {"shocked": .4}, "n": ["深度电离", "Deep Ionise"], "d": ["易伤再 +40%", "Exposure +40% more"]},
	"arc_ion_3": {"fx": {"storm": 3.0}, "n": ["雷暴", "Thunderstorm"], "d": ["每 1.5 秒随机落 3 道雷", "Every 1.5 s, 3 bolts strike at random"]},
	"arc_ion_4": {"fx": {"react": .5}, "n": ["共振", "Resonance"], "d": ["元素反应伤害 +50%", "Elemental reactions +50%"]},
	"arc_discharge_1": {"fx": {"zap": .15}, "n": ["高频放电", "Rapid Discharge"], "d": ["命中放电概率 +15%", "+15% arc chance on hit"]},
	"arc_discharge_2": {"fx": {"arcburst": .3}, "n": ["电爆", "Arc Burst"], "d": ["电弧命中点小范围爆裂", "Arcs burst where they land"]},
	"arc_discharge_3": {"fx": {"shockarc": .5}, "n": ["余电", "Afterdischarge"], "d": ["带电的敌人被击毁时再放一道电弧", "Charged threats throw an arc when destroyed"]},
	"arc_discharge_4": {"fx": {"arcstorm": 20.0}, "n": ["雷霆", "Thunderhead"], "d": ["电弧每累计命中 20 次，降下一次强化雷暴", "Every 20 arc hits call a heavy storm"]},
	"blast_chain_1": {"fx": {"burstdmg": .8}, "n": ["高能装药", "High Charge"], "d": ["爆炸伤害 +80%", "Blast damage +80%"]},
	"blast_chain_2": {"fx": {"burstrad": .4}, "n": ["冲击扩散", "Shock Spread"], "d": ["爆炸范围 +40%", "Blast radius +40%"]},
	"blast_chain_3": {"fx": {"burstboss": 1.0}, "n": ["重型爆破", "Heavy Blast"], "d": ["爆炸也伤巨型威胁", "Blasts hit colossi too"]},
	"blast_chain_4": {"fx": {"burstchain": 3.0}, "n": ["连环殉爆", "Chain Reaction"], "d": ["被爆炸炸毁的敌人再炸一次，最多传 3 层", "Threats a blast destroys blow up in turn, up to 3 deep"]},
	"blast_burn_1": {"fx": {"burn": 1.0}, "n": ["引燃", "Ignite"], "d": ["命中点燃敌人", "Hits set threats alight"]},
	"blast_burn_2": {"fx": {"spread": 2.0}, "n": ["烈焰扩散", "Wildfire"], "d": ["燃烧的敌人被击毁时把火传给 2 个邻居", "Burning threats pass the fire to 2 neighbours when they die"]},
	"blast_burn_3": {"fx": {"burnblast": 1.0}, "n": ["烈焰殉爆", "Firestorm"], "d": ["烧死的敌人必定爆燃", "Threats that burn to death always explode"]},
	"blast_burn_4": {"fx": {"burntime": .5, "burnamp": .5}, "n": ["白热", "White Heat"], "d": ["燃烧伤害与时长 +50%", "Burns last and hurt 50% more"]},
	"blast_clear_1": {"fx": {"burstdmg": .3}, "n": ["装药强化", "Packed Charge"], "d": ["殉爆伤害再 +30%", "Detonations +30% damage"]},
	"blast_clear_2": {"fx": {"cashkill": .15}, "n": ["清场奖励", "Clearance Pay"], "d": ["每次击毁额外 +15% 资金", "Every kill pays 15% more"]},
	"blast_clear_3": {"fx": {"cull": .1}, "n": ["处决", "Cull"], "d": ["普通敌人低于 10% 生命直接击毁", "Threats below 10% are destroyed outright"]},
	"blast_clear_4": {"fx": {"packburst": 1.0}, "n": ["清扫", "Sweep"], "d": ["精英集群和先锋护卫受爆炸伤害 ×2", "Elite packs and vanguard escorts take double blast damage"]},
}
# Old saves (step 3) had three one-off specialisations per protocol: each becomes a branch's stage I.
const OLD_SPECS := {"spec_volley_1": "volley_focus_1", "spec_volley_2": "volley_pierce_1", "spec_volley_3": "volley_load_1",
	"spec_arc_1": "arc_conduct_1", "spec_arc_2": "arc_ion_1", "spec_arc_3": "arc_discharge_1",
	"spec_blast_1": "blast_chain_1", "spec_blast_2": "blast_burn_1", "spec_blast_3": "blast_clear_1"}
const OLD_COST := {"1": 6.0, "2": 10.0, "3": 15.0}
# The trunk each protocol leans on (Q6): its stack-tax line moves from 20 to 40 levels, 20% off.
const BOOSTED := {"volley": ["reload"], "arc": ["area", "targets"], "blast": ["damage"]}

static func spec_protocol(id: String) -> String:
	return id.get_slice("_", 0)

static func spec_branch(id: String) -> String:
	return id.get_slice("_", 1)

static func spec_stage(id: String) -> int:
	return int(id.get_slice("_", 2))

static func boosted(ctx, key: String) -> bool:
	return ctx.protocol != "" and not ctx.siege and key in BOOSTED.get(ctx.protocol, [])

static func protocol_open(ctx) -> bool:
	return int(ctx.stage) >= PROTOCOL_OPEN and not ctx.siege

static func can_switch(ctx) -> bool:
	# Between waves and between chapters (and before a protocol is first chosen).
	return ctx.protocol == "" or ctx.mode in ["intermission", "transition", "gate", "cleared"]

static func specs_of(p: String) -> Array:
	# Branch by branch, stage by stage.
	var out: Array = []
	for br in BRANCHES.get(p, []):
		for s in range(1, 5):
			out.append("%s_%s_%d" % [p, br[0], s])
	return out

static func next_in_branch(ctx, branch: String) -> String:
	# The branch's next stage to buy ("" when it is complete).
	for s in range(1, 5):
		var id: String = "%s_%s_%d" % [ctx.protocol, branch, s]
		if not id in ctx.specs:
			return id
	return ""

static func spec_open(ctx, id: String) -> bool:
	return int(ctx.stage) >= int(SPEC_OPEN[spec_stage(id) - 1])

static func sync(ctx) -> void:
	# Fold the owned specialisations into the protocol's fx table.
	var list: Array = []
	for id in ctx.specs:
		if SPECS.has(id):
			list.append(SPECS[id].fx)
	for key in ctx.nodes:
		if int(ctx.nodes[key]) >= ABILITY_LEVEL and ABILITIES.has(int(key)) and ABILITIES[int(key)].has("fx") and not ctx.siege:
			list.append(ABILITIES[int(key)].fx)
	ctx.proto.extra_fx = list
	ctx.proto.cache.clear()

static func choose(ctx, p: String) -> bool:
	if not PROTOCOLS.has(p) or not protocol_open(ctx) or p == ctx.protocol or not can_switch(ctx):
		return false
	ctx.research += ctx.spec_spent  # changing keeps nothing: what was paid comes back
	ctx.spec_spent = 0.0
	ctx.specs = []
	ctx.protocol = p
	ctx.spec_state = {}  # running counters (streaks, arc tallies) go with the old protocol
	sync(ctx)
	ctx.protocol_changed.emit(p)
	return true

static func spec_cost(id: String) -> float:
	return float(SPEC_COST[clampi(spec_stage(id), 1, 4) - 1])

static func spec_ready(ctx, id: String) -> bool:
	# In order: the second needs the first, the third the second.
	if not SPECS.has(id) or spec_protocol(id) != ctx.protocol or id in ctx.specs or not spec_open(ctx, id):
		return false
	var s: int = spec_stage(id)
	return s == 1 or ("%s_%s_%d" % [ctx.protocol, spec_branch(id), s - 1]) in ctx.specs

static func spec_price(ctx, id: String) -> float:
	# 6.3 opportunity cost: the second branch's stage costs ×1.5, the third ×2.25 (focus one first).
	var same: int = 0
	for other in ctx.specs:
		if spec_protocol(str(other)) == spec_protocol(id) and spec_stage(str(other)) == spec_stage(id):
			same += 1
	return spec_cost(id) * pow(SPEC_SAME, same)

static func buy_spec(ctx, id: String) -> bool:
	if not spec_ready(ctx, id) or ctx.research + 0.00001 < spec_price(ctx, id):
		return false
	var paid: float = spec_price(ctx, id)
	ctx.research -= paid
	ctx.spec_spent += paid
	ctx.specs.append(id)
	sync(ctx)
	return true

static func core_discount(ctx, big: String) -> float:
	# The chosen protocol's core big upgrade is cheaper.
	if ctx.protocol != "" and str(PROTOCOLS[ctx.protocol].core) == big:
		return 1.0 - PROTOCOL_DISCOUNT
	return 1.0

# --- Autonomy modules (step 5, design/尺度跃迁重构.md §2): automation that runs on autonomy energy.
# Each opens with a chapter; the player can switch each off; the autonomy share powers them top to
# bottom, each needing a fixed amount (Jev 11-28: fixed thresholds, list in the network view).
# Before the split opens (chapter 4) there is no autonomy share, so what is open runs free.
const MODULES := {
	"threat": {"open": 1, "need": 1.0, "n": ["威胁排序", "Threat sort"], "d": ["炮火优先打精英、波峰和先锋舰", "Guns go for elites, packs and vanguards first"]},
	"autowave": {"open": 4, "need": 3.0, "n": ["自动叫波", "Auto call"], "d": ["场面清空就提前叫下一波", "Calls the rest of the wave once the field is clear"]},
	"autobig": {"open": 5, "need": 8.0, "n": ["自动大升级", "Auto big upgrades"], "d": ["科研够了就按推荐顺序买大升级", "Buys big upgrades in order once research allows"]},
	"selfbuild": {"open": 9, "need": 30.0, "n": ["文明自治", "Self-building"], "d": ["节点用闲钱自己扩建", "Nodes expand themselves with spare money"]},
}
const MODULE_ORDER := ["threat", "autowave", "autobig", "selfbuild"]

static func module_open(ctx, key: String) -> bool:
	return not ctx.siege and int(ctx.stage) >= int(MODULES[key].open)

static func powered(ctx) -> Dictionary:
	# key -> true when it runs now. Top to bottom, each takes its need out of the autonomy energy.
	var out: Dictionary = {}
	var free: bool = int(ctx.stage) < SPLIT_OPEN
	var budget: float = autonomy(ctx)
	for key in MODULE_ORDER:
		var on: bool = false
		if module_open(ctx, key) and not key in ctx.modules_off:
			if free:
				on = true
			elif budget + 0.00001 >= module_need(ctx, key):
				budget -= module_need(ctx, key)
				on = true
		out[key] = on
	return out

static func module_on(ctx, key: String) -> bool:
	return bool(powered(ctx).get(key, false))

static func toggle_module(ctx, key: String) -> void:
	if key in ctx.modules_off:
		ctx.modules_off.erase(key)
	else:
		ctx.modules_off.append(key)

static func spec_reserve(ctx) -> float:
	# What auto big upgrades leaves untouched (6.2): the price of the cheapest specialisation the
	# player can buy right now, so automation never spends the research saved for it.
	var low: float = 0.0
	for id in specs_of(ctx.protocol):
		if spec_ready(ctx, id):
			low = spec_price(ctx, id) if low <= 0.0 else minf(low, spec_price(ctx, id))
	return low

static func next_big(ctx) -> String:
	# What auto big upgrades buys next: the protocol's core first, then the cheapest in research.
	var Data = load("res://scripts/tech_tree_data.gd")
	var best: String = ""
	var best_cost: float = INF
	for id in Data.BIG_RESEARCH:
		if Data.owned(ctx, id) or not Data.blockers(ctx, id).is_empty():
			continue
		var cost: float = Data.price(ctx, id)
		if ctx.protocol != "" and str(PROTOCOLS[ctx.protocol].core) == id:
			cost -= 1000.0
		if cost < best_cost:
			best_cost = cost
			best = id
	return best

# --- Body specialisation (step 6, chapter 3): a converted body at one star or more takes a role for
# research: clear (reaches twice the targets, a little less damage), pierce (more damage), support
# (the bodies next to it in its chapter fire faster). Changing it costs the price again.
const ROLE_OPEN := 2       # chapter 3
const ROLE_COST := 2.0     # research
const ROLES := {
	"clear": {"n": ["清群", "Sweep"], "d": ["覆盖目标 ×2，伤害 ×0.85", "Reaches ×2 targets, ×0.85 damage"]},
	"pierce": {"n": ["破甲", "Pierce"], "d": ["伤害 ×1.5", "×1.5 damage"]},
	"support": {"n": ["支援", "Support"], "d": ["同章相邻的天体炮射速 +25%", "Bodies beside it in its chapter fire 25% faster"]},
}
const ROLE_ORDER := ["clear", "pierce", "support"]

static func role_open(ctx, body_stage: int, slot: int) -> bool:
	return not ctx.siege and int(ctx.stage) >= ROLE_OPEN and ctx.star_of(body_stage, slot) >= 1

static func role_of(ctx, body_stage: int, slot: int) -> String:
	return str(ctx.body_roles.get("%d:%d" % [body_stage, slot], ""))

static func set_role(ctx, body_stage: int, slot: int, role: String) -> bool:
	if not ROLES.has(role) or not role_open(ctx, body_stage, slot) or role_of(ctx, body_stage, slot) == role:
		return false
	if ctx.research + 0.00001 < ROLE_COST:
		return false
	ctx.research = maxf(0.0, ctx.research - ROLE_COST)
	ctx.body_roles["%d:%d" % [body_stage, slot]] = role
	ctx.checkpoint.emit()
	return true

static func role_damage(ctx, body_stage: int, slot: int) -> float:
	match role_of(ctx, body_stage, slot):
		"clear":
			return .85
		"pierce":
			return 1.5
	return 1.0

static func role_cover(ctx, body_stage: int, slot: int) -> int:
	return 2 if role_of(ctx, body_stage, slot) == "clear" else 1

static func role_rate(ctx, body_stage: int, slot: int) -> float:
	if ctx.body_roles.is_empty():
		return 1.0
	if role_of(ctx, body_stage, slot - 1) == "support" or role_of(ctx, body_stage, slot + 1) == "support":
		return 1.25
	return 1.0

# --- Node growth (6.1, design v2): milestones double a node's yield; at ABILITY_LEVEL it gains its
# own ability, one per node. The card shows only the next breakthrough.
const MILESTONES := [5, 10, 25, 50, 100]
const ABILITY_LEVEL := 10
const ABILITIES := {
	0: {"n": ["资金收益 +20%", "Funds +20%"], "fx": {"cash": .2}},
	1: {"n": ["科研 +20%", "Research +20%"]},
	2: {"n": ["天体炮射速 +15%", "Bodies fire 15% faster"], "fx": {"bodyrate": .15}},
	3: {"n": ["火力方向效率 +25%", "Firepower share +25% effective"]},
	4: {"n": ["自治需求 −30%", "Autonomy needs −30%"]},
	5: {"n": ["连线收益 +50%", "Links +50%"]},
	6: {"n": ["主副协议协同 +50%", "Protocol synergy +50%"]},
	7: {"n": ["全局规则效果 +50%", "Global rules +50%"]},
	8: {"n": ["大招充能 +20%", "Ultimate charges 20% faster"], "fx": {"ult": .2}},
}

static func has_ability(ctx, s: int) -> bool:
	return not ctx.siege and node_level(ctx, s) >= ABILITY_LEVEL

static func research_boost(ctx) -> float:
	return 1.2 if has_ability(ctx, 1) else 1.0

static func module_need(ctx, key: String) -> float:
	return float(MODULES[key].need) * (.7 if has_ability(ctx, 4) else 1.0)

static func next_milestone(level: int) -> int:
	# The next level that brings something: a doubling, the ability, or both. 0 when none is left.
	for m in MILESTONES:
		if level < int(m):
			return int(m)
	return 0

# --- Split breakthroughs (6.4, Jev: absolute steps): firepower's and research's energy passing 10 / 40 /
# 160 / 640 is a breakthrough — firepower ×1.1 more, research +25% more, per step. Autonomy has none
# (V3.0.1): what is left over after the running modules drives the bodies' fire rate instead.
const SPLIT_TIERS := [10.0, 40.0, 160.0, 640.0]
const SPLIT_GAIN := [.1, .25, 0.0]
const AUTO_BODY_K := .05

static func sent(ctx, i: int) -> float:
	return energy(ctx) * float(split(ctx)[i]) if not ctx.siege else 0.0

static func split_tier(ctx, i: int) -> int:
	var e: float = sent(ctx, i)
	var n: int = 0
	for t in SPLIT_TIERS:
		if e + 0.00001 >= float(t):
			n += 1
	return n

static func modules_drawing(ctx) -> float:
	# What the modules actually running draw from the autonomy share.
	if int(ctx.stage) < SPLIT_OPEN:
		return 0.0
	var c: float = 0.0
	var on: Dictionary = powered(ctx)
	for key in on:
		if bool(on[key]):
			c += module_need(ctx, key)
	return c

static func autonomy_surplus(ctx) -> float:
	return maxf(0.0, autonomy(ctx) - modules_drawing(ctx))

static func autonomy_body_rate(ctx) -> float:
	# V3.0.1: M_A = 1 + 0.05 log2(1 + surplus): the bodies fire faster on spare autonomy energy.
	if ctx.siege:
		return 1.0
	return 1.0 + AUTO_BODY_K * log(1.0 + autonomy_surplus(ctx)) / log(2.0)

static func next_tier_at(ctx, i: int) -> float:
	# The energy this direction needs for its next breakthrough (0 when all four are done).
	var n: int = split_tier(ctx, i)
	return float(SPLIT_TIERS[n]) if n < SPLIT_TIERS.size() else 0.0
