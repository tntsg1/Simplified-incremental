extends RefCounted
# The Defense Circuit: the in-run tech tree that replaced the upgrade shop.
# A command core feeds eight trunk chips (the repeatable numeric upgrades, keyed by
# upgrade key). Each trunk powers a row of mechanic chips (protocol cards, protocol.gd
# CARDS); a chip needs its trunk at a level and the chip before it in its row. Reaction
# chips bridge two or three rows. Peripheral chips sit on the core.

const Protocol = preload("res://scripts/protocol.gd")

# Rows top to bottom: trunk upgrade key and its chips as [card id, trunk level needed].
const ROWS: Array = [
	{"trunk": "damage", "chips": [["hi_ex", 4], ["armor_piercer", 15], ["cull_line", 22], ["execution", 30], ["headhunter", 40], ["glass_cannon", 50]]},
	{"trunk": "reload", "chips": [["twin_mount", 2], ["reinforced", 20], ["shield_array", 30], ["overclock", 40]]},
	{"trunk": "crit", "chips": [["deadly_crit", 2], ["arc_chain", 6], ["static_field", 40]]},
	{"trunk": "area", "chips": [["detonation", 2]]},
	{"trunk": "pierce", "chips": [["ignite", 3], ["fuel", 10], ["napalm", 16], ["searing", 22], ["wildfire", 30]]},
	{"trunk": "targets", "chips": [["chill_wave", 3], ["deep_freeze", 8], ["brittle", 14], ["permafrost", 20], ["shatter", 28]]},
	{"trunk": "turrets", "chips": [["turret_mesh", 3], ["resonance", 8], ["charge_cell", 12], ["capacitor", 18], ["surge_core", 26], ["opening_salvo", 34]]},
	{"trunk": MACHINES, "chips": [["rig_on_lever", 0], ["rig_cd_lever", 0], ["rig_up_lever", 0], ["rig_on_core", 0], ["rig_on_cord", 0], ["rig_mx_cord", 0], ["rig_on_hammer", 0], ["rig_cd_hammer", 0], ["rig_up_hammer", 0], ["rig_on_knife", 0], ["rig_cd_knife", 0], ["rig_up_knife", 0]]},
	{"trunk": BODIES, "chips": [["body_power", 0], ["body_rate", 0], ["body_reach", 0], ["body_power2", 0], ["body_rate2", 0], ["body_reach2", 0], ["body_salvo", 0]]},
]
# The machines' row (machines.gd) hangs straight off the core: nothing to level. Each machine's first
# chip opens with its chapter (as a stage) and brings the machine out; the other two then follow.
const MACHINES := "machines"
# The celestial row (TODO 348) also hangs off the core with nothing to level: it opens once a body
# has been converted, and its chips go in order.
const BODIES := "bodies"

static func free_row(key: String) -> bool:
	return key == MACHINES or key == BODIES
const RIG_STAGE := {"lever": 1, "core": 1, "cord": 2, "hammer": 4, "knife": 6}
# Reaction chips: the chips (anywhere on the board) that must all be lit first.
const BRIDGES: Array = [
	{"id": "thermal_shock", "from": ["ignite", "chill_wave"]},
	{"id": "magma_core", "from": ["ignite", "timed_fuse"]},
	{"id": "overload_core", "from": ["ignite", "conductor"]},
	{"id": "superconductor", "from": ["chill_wave", "conductor"]},
	{"id": "catalyst", "from": ["ignite", "chill_wave", "conductor"]},
]
# The ladder (TODO 388): each chapter's two big upgrades, bottom step first, and the combos that
# light by themselves once both of their upgrades are held.
const BIG: Array[String] = ["twin_mount", "hi_ex", "deadly_crit", "arc_chain", "rig_mx_cord", "detonation"]
const COMBOS: Array = [
	{"id": "combo_twin", "from": ["twin_mount", "deadly_crit"]},
	{"id": "combo_blast", "from": ["hi_ex", "detonation"]},
	{"id": "combo_storm", "from": ["deadly_crit", "arc_chain"]},
]

static func shown_as(id: String) -> String:
	# A chip a big upgrade grants is not on the board itself: the upgrade stands for it.
	for big in BIG:
		if id in Protocol.CARDS[big].get("grants", []):
			return big
	return id

static func shown_parents(b: Dictionary) -> Array:
	return b.from.map(func(p): return shown_as(str(p)))

static func combo(id: String) -> Dictionary:
	for c in COMBOS:
		if str(c.id) == id:
			return c
	return {}

static func settle(sim) -> Array[String]:
	# Powers what a held big upgrade grants and lights every combo now complete; returns the combos lit.
	var lit: Array[String] = []
	for id in BIG:
		if owned(sim, id):
			for g in Protocol.CARDS[id].get("grants", []):
				if not owned(sim, str(g)):
					sim.proto.held.append(str(g))
	for c in COMBOS:
		if not owned(sim, str(c.id)) and c.from.all(func(p): return owned(sim, str(p))):
			sim.proto.held.append(str(c.id))
			lit.append(str(c.id))
	sim.proto.cache.clear()
	return lit

# Peripherals on the core: economy cards bought straight off the core.
const CORE_CHIPS: Array[String] = ["war_bonds", "bulk_order"]

# Price of a mechanic chip, in units of its trunk's next level price.
static var big_scale: float = 1.0  # (tests: one knob on the big upgrades' price)
const CHIP_PRICE := 3.0
const CHIP_STEP := 1.5     # each chip further along its row costs this many units more
const KEY_PRICE := 2.0     # an archetype key chip (opens a status) costs this much more
const BRIDGE_PRICE := 10.0 # reaction chips, in units of the dearest parent trunk
const CORE_PRICE := 6.0    # core peripherals, in units of the warhead trunk

static func row_of(id: String) -> int:
	for r in range(ROWS.size()):
		for chip in ROWS[r].chips:
			if str(chip[0]) == id:
				return r
	return -1

static func slot_of(id: String) -> int:
	var r: int = row_of(id)
	if r < 0:
		return -1
	for i in range(ROWS[r].chips.size()):
		if str(ROWS[r].chips[i][0]) == id:
			return i
	return -1

static func bridge(id: String) -> Dictionary:
	for b in BRIDGES:
		if str(b.id) == id:
			return b
	return {}

static func all_chips() -> Array[String]:
	var out: Array[String] = []
	out.append_array(CORE_CHIPS)
	for row in ROWS:
		for chip in row.chips:
			out.append(str(chip[0]))
	for b in BRIDGES:
		out.append(str(b.id))
	return out

static func upgrade_index(sim, key: String) -> int:
	for i in range(sim.catalog.upgrades.size()):
		if str(sim.catalog.upgrades[i].key) == key:
			return i
	return -1

static func rig_stage(id: String) -> int:
	return int(RIG_STAGE[id.substr(7)])

static func trunk_open(sim, key: String) -> bool:
	if key == MACHINES:
		return int(sim.stage) >= int(RIG_STAGE.lever)
	if key == BODIES:
		return true
	var i: int = upgrade_index(sim, key)
	return i >= 0 and sim.stage >= int(sim.catalog.upgrades[i].unlock_stage) and not bool(sim.catalog.upgrades[i].retired)

static func owned(sim, id: String) -> bool:
	return id in sim.proto.held

static func need_level(id: String) -> int:
	var r: int = row_of(id)
	return 0 if r < 0 else int(ROWS[r].chips[slot_of(id)][1])

static func blockers(sim, id: String) -> Array[String]:
	# What still stands between the player and this chip, in plain words (empty = it can be bought).
	var out: Array[String] = []
	var r: int = row_of(id)
	if r >= 0:
		var key: String = str(ROWS[r].trunk)
		if not trunk_open(sim, key):
			out.append("trunk_locked")
			return out
		if key == BODIES:
			if sim.total_bodies() == 0:
				out.append("no_body")
			elif slot_of(id) > 0 and not owned(sim, str(ROWS[r].chips[slot_of(id) - 1][0])):
				out.append("previous")
			return out
		if key == MACHINES:
			if int(sim.stage) < rig_stage(id):
				out.append("chapter")
			elif not id.begins_with("rig_on_") and not owned(sim, "rig_on_" + id.substr(7)):
				out.append("previous")
			return out
		if int(sim.levels.get(key, 0)) < need_level(id):
			out.append("level")
		var s: int = slot_of(id)
		if s > 0 and not owned(sim, str(ROWS[r].chips[s - 1][0])):
			out.append("previous")
	elif not combo(id).is_empty():
		out.append("combo")  # never bought: it lights by itself once both upgrades are held
	elif not bridge(id).is_empty():
		for parent in bridge(id).from:
			if not owned(sim, str(parent)):
				out.append("parents")
				break
	return out

# Big upgrades are bought with research (TODO 399), not money: their price in research.
const BIG_RESEARCH := {"twin_mount": 4.0, "hi_ex": 5.0, "deadly_crit": 8.0, "arc_chain": 10.0, "detonation": 12.0, "rig_mx_cord": 14.0}

static func uses_research(id: String) -> bool:
	return BIG_RESEARCH.has(id)

static func wallet(sim, id: String) -> float:
	# What the price of `id` is paid from.
	return float(sim.research) if uses_research(id) else float(sim.money)

static func price(sim, id: String) -> float:
	if uses_research(id):
		return float(BIG_RESEARCH[id]) * Civ.core_discount(sim, id)
	var r: int = row_of(id)
	if r >= 0:
		var machines: bool = free_row(str(ROWS[r].trunk))
		var units: float = CHIP_PRICE + CHIP_STEP * (slot_of(id) / 3 if str(ROWS[r].trunk) == MACHINES else slot_of(id))
		if bool(Protocol.CARDS.get(id, {}).get("key", false)):
			units += KEY_PRICE
		if Protocol.CARDS.get(id, {}).has("units"):
			units = float(Protocol.CARDS[id].units) * big_scale  # a big upgrade has its own price
		return sim.upgrade_cost(upgrade_index(sim, "damage" if machines else str(ROWS[r].trunk))) * units * sim.proto.mult("chipcost")
	if not bridge(id).is_empty():
		var dearest: float = 0.0
		for parent in bridge(id).from:
			var pr: int = row_of(str(parent))
			dearest = maxf(dearest, sim.upgrade_cost(upgrade_index(sim, str(ROWS[pr].trunk))))
		return dearest * BRIDGE_PRICE * sim.proto.mult("chipcost")
	return sim.upgrade_cost(upgrade_index(sim, "damage")) * CORE_PRICE

static func buy(sim, id: String) -> bool:
	if owned(sim, id) or not Protocol.CARDS.has(id) or not blockers(sim, id).is_empty():
		return false
	var cost: float = price(sim, id)
	if wallet(sim, id) + 0.00001 < cost:
		return false
	if uses_research(id):
		sim.research = maxf(0.0, sim.research - cost)
	else:
		sim.money = maxf(0.0, sim.money - cost)
	sim.proto.held.append(id)
	settle(sim)
	sim.checkpoint.emit()
	return true
